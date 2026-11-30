//! `zeroos-gpu-status`: serves `org.zeroos.GpuStatus1` on the session bus and refreshes it every
//! 3 s from sysfs and, only while the dGPU is awake and at most once per 15 s, NVML (design:
//! zeroos-status-bar.md, OS-73, OS-187).
//! Takes no options. Exits 1 on a bus error; systemd's SIGTERM stops it cleanly.

use std::collections::HashMap;
use std::path::Path;
use std::process::ExitCode;
use std::thread;
use std::time::{Duration, Instant};

use nvml_wrapper::Nvml;
use zbus::blocking::connection;
use zbus::interface;
use zbus::names::BusName;
use zbus::zvariant::Value;
use zeroos_gpu_status::{FigureSource, Figures, MIN_NVML_INTERVAL, Reading, Sampler, bytes_to_mib};

/// Well-known bus name, object path and interface of the design's section 4.
const BUS_NAME: &str = "org.zeroos.GpuStatus1";
const OBJECT_PATH: &str = "/org/zeroos/GpuStatus";
const INTERFACE: &str = "org.zeroos.GpuStatus1";
/// Where sysfs lists PCI devices.
const DEVICES: &str = "/sys/bus/pci/devices";
/// Interval between readings.
const TICK: Duration = Duration::from_secs(3);

/// Reads figures through NVML. NVML is opened for each reading and dropped (`nvmlShutdown`) at
/// the end of it, so the helper never holds the device open between ticks (V-SH15).
struct NvmlSource;

impl FigureSource for NvmlSource {
    fn figures(&self, pci_bus_id: &str) -> Option<Figures> {
        let nvml = Nvml::init().ok()?;
        let device = nvml.device_by_pci_bus_id(pci_bus_id).ok()?;
        let utilization = device.utilization_rates().ok()?;
        let memory = device.memory_info().ok()?;
        Some(Figures {
            utilization_percent: utilization.gpu,
            vram_used_mib: bytes_to_mib(memory.used),
            vram_total_mib: bytes_to_mib(memory.total),
        })
    }
}

/// The D-Bus object: read-only properties over the last reading.
struct GpuStatus {
    reading: Reading,
}

#[interface(name = "org.zeroos.GpuStatus1")]
impl GpuStatus {
    /// `none`, `asleep`, `unavailable` or `active`.
    #[zbus(property(emits_changed_signal = "true"), name = "State")]
    fn state(&self) -> String {
        self.reading.state.as_str().to_owned()
    }

    /// GPU utilisation, 0 to 100; 0 unless `State` is `active`.
    #[zbus(property(emits_changed_signal = "true"), name = "UtilizationPercent")]
    fn utilization_percent(&self) -> u32 {
        self.reading.figures.utilization_percent
    }

    /// Used VRAM in MiB; 0 unless `State` is `active`.
    #[zbus(property(emits_changed_signal = "true"), name = "VramUsedMiB")]
    fn vram_used_mib(&self) -> u32 {
        self.reading.figures.vram_used_mib
    }

    /// Total VRAM in MiB; 0 unless `State` is `active`.
    #[zbus(property(emits_changed_signal = "true"), name = "VramTotalMiB")]
    fn vram_total_mib(&self) -> u32 {
        self.reading.figures.vram_total_mib
    }
}

/// The properties that differ between two readings, as `PropertiesChanged` carries them.
fn changed_properties(old: &Reading, new: &Reading) -> HashMap<&'static str, Value<'static>> {
    let mut changed = HashMap::new();
    if old.state != new.state {
        changed.insert("State", Value::from(new.state.as_str()));
    }
    let (o, n) = (old.figures, new.figures);
    if o.utilization_percent != n.utilization_percent {
        changed.insert("UtilizationPercent", Value::from(n.utilization_percent));
    }
    if o.vram_used_mib != n.vram_used_mib {
        changed.insert("VramUsedMiB", Value::from(n.vram_used_mib));
    }
    if o.vram_total_mib != n.vram_total_mib {
        changed.insert("VramTotalMiB", Value::from(n.vram_total_mib));
    }
    changed
}

/// Asks the bus daemon to answer `org.freedesktop.DBus.Peer.Ping`. An idle service otherwise makes
/// no call and would never notice that its session bus is gone; the error makes it exit 1, as a
/// bus error should (zeroos-status-bar.md section 4).
fn ping_bus(conn: &zbus::blocking::Connection) -> zbus::Result<()> {
    conn.call_method(
        Some("org.freedesktop.DBus"),
        "/org/freedesktop/DBus",
        Some("org.freedesktop.DBus.Peer"),
        "Ping",
        &(),
    )?;
    Ok(())
}

fn run() -> zbus::Result<()> {
    let devices = Path::new(DEVICES);
    let start = Instant::now();
    let mut sampler = Sampler::new(MIN_NVML_INTERVAL);
    let mut last = sampler.tick(devices, &NvmlSource, start.elapsed());
    let conn = connection::Builder::session()?
        .serve_at(OBJECT_PATH, GpuStatus { reading: last })?
        .name(BUS_NAME)?
        .build()?;
    loop {
        thread::sleep(TICK);
        ping_bus(&conn)?;
        let now = sampler.tick(devices, &NvmlSource, start.elapsed());
        if now == last {
            continue;
        }
        conn.object_server()
            .interface::<_, GpuStatus>(OBJECT_PATH)?
            .get_mut()
            .reading = now;
        let changed = changed_properties(&last, &now);
        conn.emit_signal(
            None::<BusName<'_>>,
            OBJECT_PATH,
            "org.freedesktop.DBus.Properties",
            "PropertiesChanged",
            &(INTERFACE, changed, Vec::<&str>::new()),
        )?;
        last = now;
    }
}

fn main() -> ExitCode {
    match run() {
        Ok(()) => ExitCode::SUCCESS,
        Err(err) => {
            eprintln!("zeroos-gpu-status: {err}");
            ExitCode::FAILURE
        }
    }
}
