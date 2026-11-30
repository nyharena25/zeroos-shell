//! The reading logic of `zeroos-gpu-status`: find the NVIDIA display device in sysfs, read its
//! runtime power state, and ask for figures only while it is already awake (OS-40). The binary
//! (`main.rs`) publishes the result on the session bus as `org.zeroos.GpuStatus1`.
//!
//! Design: `ZeroOS/docs/os/components/zeroos-status-bar.md` (OS-73), sections 2, 4 and 9.

use std::fs;
use std::path::{Path, PathBuf};
use std::time::Duration;

/// PCI vendor ID of NVIDIA, as sysfs writes it in `vendor`.
pub const NVIDIA_VENDOR: &str = "0x10de";

/// The `State` property: which of the four cases of the design's section 9 applies.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum State {
    /// No NVIDIA display device in sysfs.
    None,
    /// The device exists and its `runtime_status` is not `active`; it was not woken.
    Asleep,
    /// The device is awake but NVML gave no reading.
    Unavailable,
    /// The device is awake and the figures are valid.
    Active,
}

impl State {
    /// The string published on D-Bus: `none`, `asleep`, `unavailable` or `active`.
    pub const fn as_str(self) -> &'static str {
        match self {
            Self::None => "none",
            Self::Asleep => "asleep",
            Self::Unavailable => "unavailable",
            Self::Active => "active",
        }
    }
}

/// Figures read through NVML while the device is awake.
#[derive(Debug, Clone, Copy, Default, PartialEq, Eq)]
pub struct Figures {
    /// GPU utilisation over NVML's last sample period, 0 to 100.
    pub utilization_percent: u32,
    /// Used video memory in MiB.
    pub vram_used_mib: u32,
    /// Total video memory in MiB.
    pub vram_total_mib: u32,
}

/// One reading: the state and, only when it is [`State::Active`], the figures (zero otherwise).
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Reading {
    /// Which case applies.
    pub state: State,
    /// The figures; all zero unless `state` is [`State::Active`].
    pub figures: Figures,
}

impl Reading {
    /// A reading with no figures, for every state but [`State::Active`].
    pub const fn without_figures(state: State) -> Self {
        Self {
            state,
            figures: Figures {
                utilization_percent: 0,
                vram_used_mib: 0,
                vram_total_mib: 0,
            },
        }
    }
}

/// Something that reads [`Figures`] for one PCI device. The binary implements it over NVML;
/// tests use fakes that count their calls.
pub trait FigureSource {
    /// Figures for the device at `pci_bus_id` (for example `0000:01:00.0`), or `None` when they
    /// cannot be read.
    fn figures(&self, pci_bus_id: &str) -> Option<Figures>;
}

/// Converts bytes to whole MiB, saturating at `u32::MAX`.
pub fn bytes_to_mib(bytes: u64) -> u32 {
    u32::try_from(bytes / (1024 * 1024)).unwrap_or(u32::MAX)
}

fn read_trimmed(path: &Path) -> Option<String> {
    fs::read_to_string(path).ok().map(|s| s.trim().to_owned())
}

/// The first NVIDIA device of PCI class "display controller" (`0x03....`) under `devices`
/// (normally `/sys/bus/pci/devices`), in name order. Other NVIDIA functions such as the HDMI
/// audio device are skipped.
pub fn find_nvidia_display(devices: &Path) -> Option<PathBuf> {
    let mut entries: Vec<PathBuf> = fs::read_dir(devices)
        .ok()?
        .filter_map(|entry| entry.ok().map(|e| e.path()))
        .collect();
    entries.sort();
    entries.into_iter().find(|dev| {
        read_trimmed(&dev.join("vendor")).as_deref() == Some(NVIDIA_VENDOR)
            && read_trimmed(&dev.join("class")).is_some_and(|c| c.starts_with("0x03"))
    })
}

/// The shortest time between two NVML calls (OS-187). Each call restarts the driver's
/// runtime-suspend idle timer; read more often than that timer, the dGPU never suspends again.
pub const MIN_NVML_INTERVAL: Duration = Duration::from_secs(15);

/// Turns ticks into readings. sysfs is read on every tick and never resumes the device; the
/// [`FigureSource`] is asked only when `power/runtime_status` is exactly `active` (OS-40) and at
/// most once per `min_interval` (OS-187); in between, the last answer is reused.
#[derive(Debug, Clone)]
pub struct Sampler {
    min_interval: Duration,
    /// When the source was last asked (on the caller's monotonic clock) and what it answered.
    last_call: Option<(Duration, Option<Figures>)>,
}

impl Sampler {
    /// A sampler that asks the source at most once per `min_interval`.
    pub const fn new(min_interval: Duration) -> Self {
        Self {
            min_interval,
            last_call: None,
        }
    }

    /// One tick at time `now` (any monotonic clock, for example time since start).
    pub fn tick(&mut self, devices: &Path, source: &impl FigureSource, now: Duration) -> Reading {
        let Some(dev) = find_nvidia_display(devices) else {
            return Reading::without_figures(State::None);
        };
        if read_trimmed(&dev.join("power/runtime_status")).as_deref() != Some("active") {
            return Reading::without_figures(State::Asleep);
        }
        let due = self
            .last_call
            .is_none_or(|(at, _)| now.saturating_sub(at) >= self.min_interval);
        if due {
            let answer = dev
                .file_name()
                .and_then(|n| n.to_str())
                .and_then(|id| source.figures(id));
            self.last_call = Some((now, answer));
        }
        match self.last_call {
            Some((_, Some(figures))) => Reading {
                state: State::Active,
                figures,
            },
            _ => Reading::without_figures(State::Unavailable),
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::cell::{Cell, RefCell};
    use std::sync::atomic::{AtomicUsize, Ordering};

    /// A fresh, empty folder standing in for `/sys/bus/pci/devices`.
    fn devices_dir() -> PathBuf {
        static N: AtomicUsize = AtomicUsize::new(0);
        let dir = std::env::temp_dir().join(format!(
            "zeroos-gpu-status-test-{}-{}",
            std::process::id(),
            N.fetch_add(1, Ordering::SeqCst)
        ));
        let _ = fs::remove_dir_all(&dir);
        fs::create_dir_all(&dir).unwrap();
        dir
    }

    fn add_device(devices: &Path, name: &str, vendor: &str, class: &str, status: Option<&str>) {
        let dev = devices.join(name);
        fs::create_dir_all(dev.join("power")).unwrap();
        fs::write(dev.join("vendor"), format!("{vendor}\n")).unwrap();
        fs::write(dev.join("class"), format!("{class}\n")).unwrap();
        if let Some(status) = status {
            fs::write(dev.join("power/runtime_status"), format!("{status}\n")).unwrap();
        }
    }

    struct Fake {
        answer: Option<Figures>,
        calls: Cell<usize>,
        last_id: RefCell<String>,
    }

    impl Fake {
        fn new(answer: Option<Figures>) -> Self {
            Self {
                answer,
                calls: Cell::new(0),
                last_id: RefCell::new(String::new()),
            }
        }
    }

    impl FigureSource for Fake {
        fn figures(&self, pci_bus_id: &str) -> Option<Figures> {
            self.calls.set(self.calls.get() + 1);
            *self.last_id.borrow_mut() = pci_bus_id.to_owned();
            self.answer
        }
    }

    const FIGURES: Figures = Figures {
        utilization_percent: 42,
        vram_used_mib: 1200,
        vram_total_mib: 8188,
    };

    /// A single tick of a fresh sampler.
    fn read_once(devices: &Path, source: &Fake) -> Reading {
        Sampler::new(MIN_NVML_INTERVAL).tick(devices, source, Duration::ZERO)
    }

    fn set_status(devices: &Path, name: &str, status: &str) {
        fs::write(devices.join(name).join("power/runtime_status"), status).unwrap();
    }

    #[test]
    fn nvml_is_asked_at_most_once_per_interval() {
        let d = devices_dir();
        add_device(
            &d,
            "0000:01:00.0",
            NVIDIA_VENDOR,
            "0x030000",
            Some("active"),
        );
        let fake = Fake::new(Some(FIGURES));
        let mut sampler = Sampler::new(MIN_NVML_INTERVAL);
        for s in [0, 3, 6, 9, 12] {
            let reading = sampler.tick(&d, &fake, Duration::from_secs(s));
            assert_eq!(reading.state, State::Active);
            assert_eq!(reading.figures, FIGURES, "last figures reused at {s} s");
        }
        assert_eq!(fake.calls.get(), 1, "one NVML call within 15 s (OS-187)");
        sampler.tick(&d, &fake, Duration::from_secs(15));
        assert_eq!(fake.calls.get(), 2);
    }

    #[test]
    fn asleep_ticks_never_ask_and_wake_reuses_a_recent_answer() {
        let d = devices_dir();
        add_device(
            &d,
            "0000:01:00.0",
            NVIDIA_VENDOR,
            "0x030000",
            Some("active"),
        );
        let fake = Fake::new(Some(FIGURES));
        let mut sampler = Sampler::new(MIN_NVML_INTERVAL);
        sampler.tick(&d, &fake, Duration::from_secs(0));
        set_status(&d, "0000:01:00.0", "suspended\n");
        let asleep = sampler.tick(&d, &fake, Duration::from_secs(3));
        assert_eq!(asleep, Reading::without_figures(State::Asleep));
        set_status(&d, "0000:01:00.0", "active\n");
        let awake = sampler.tick(&d, &fake, Duration::from_secs(6));
        assert_eq!(awake.figures, FIGURES);
        assert_eq!(fake.calls.get(), 1);
        sampler.tick(&d, &fake, Duration::from_secs(21));
        assert_eq!(fake.calls.get(), 2);
    }

    #[test]
    fn a_failed_answer_is_also_held_for_the_interval() {
        let d = devices_dir();
        add_device(
            &d,
            "0000:01:00.0",
            NVIDIA_VENDOR,
            "0x030000",
            Some("active"),
        );
        let fake = Fake::new(None);
        let mut sampler = Sampler::new(MIN_NVML_INTERVAL);
        for s in [0, 3, 6] {
            let reading = sampler.tick(&d, &fake, Duration::from_secs(s));
            assert_eq!(reading.state, State::Unavailable);
        }
        assert_eq!(fake.calls.get(), 1);
    }

    #[test]
    fn no_device_is_none() {
        let d = devices_dir();
        add_device(&d, "0000:00:02.0", "0x8086", "0x030000", Some("active"));
        let fake = Fake::new(Some(FIGURES));
        assert_eq!(read_once(&d, &fake), Reading::without_figures(State::None));
        assert_eq!(fake.calls.get(), 0);
    }

    #[test]
    fn missing_devices_folder_is_none() {
        let d = devices_dir().join("absent");
        let fake = Fake::new(Some(FIGURES));
        assert_eq!(read_once(&d, &fake).state, State::None);
    }

    #[test]
    fn audio_function_is_skipped() {
        let d = devices_dir();
        add_device(
            &d,
            "0000:01:00.1",
            NVIDIA_VENDOR,
            "0x040300",
            Some("active"),
        );
        assert!(find_nvidia_display(&d).is_none());
    }

    #[test]
    fn suspended_device_is_asleep_and_not_read() {
        let d = devices_dir();
        add_device(
            &d,
            "0000:01:00.0",
            NVIDIA_VENDOR,
            "0x030000",
            Some("suspended"),
        );
        let fake = Fake::new(Some(FIGURES));
        assert_eq!(
            read_once(&d, &fake),
            Reading::without_figures(State::Asleep)
        );
        assert_eq!(
            fake.calls.get(),
            0,
            "NVML must not be asked while suspended (OS-40)"
        );
    }

    #[test]
    fn missing_runtime_status_is_asleep_and_not_read() {
        let d = devices_dir();
        add_device(&d, "0000:01:00.0", NVIDIA_VENDOR, "0x030200", None);
        let fake = Fake::new(Some(FIGURES));
        assert_eq!(read_once(&d, &fake).state, State::Asleep);
        assert_eq!(fake.calls.get(), 0);
    }

    #[test]
    fn active_device_is_read_by_its_bus_id() {
        let d = devices_dir();
        add_device(&d, "0000:00:02.0", "0x8086", "0x030000", Some("active"));
        add_device(
            &d,
            "0000:01:00.0",
            NVIDIA_VENDOR,
            "0x030000",
            Some("active"),
        );
        let fake = Fake::new(Some(FIGURES));
        let reading = read_once(&d, &fake);
        assert_eq!(reading.state, State::Active);
        assert_eq!(reading.figures, FIGURES);
        assert_eq!(fake.calls.get(), 1);
        assert_eq!(fake.last_id.borrow().as_str(), "0000:01:00.0");
    }

    #[test]
    fn active_device_without_reading_is_unavailable() {
        let d = devices_dir();
        add_device(
            &d,
            "0000:01:00.0",
            NVIDIA_VENDOR,
            "0x030000",
            Some("active"),
        );
        let fake = Fake::new(None);
        assert_eq!(
            read_once(&d, &fake),
            Reading::without_figures(State::Unavailable)
        );
    }

    #[test]
    fn state_strings_match_the_design() {
        let all = [
            State::None,
            State::Asleep,
            State::Unavailable,
            State::Active,
        ];
        let names: Vec<_> = all.iter().map(|s| s.as_str()).collect();
        assert_eq!(names, ["none", "asleep", "unavailable", "active"]);
    }

    #[test]
    fn mib_conversion_rounds_down_and_saturates() {
        assert_eq!(bytes_to_mib(8_585_740_288), 8188);
        assert_eq!(bytes_to_mib(1024 * 1024 - 1), 0);
        assert_eq!(bytes_to_mib(u64::MAX), u32::MAX);
    }
}
