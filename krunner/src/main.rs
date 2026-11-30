//! `zeroos-krunner-zeroai`: serves KRunner's D-Bus runner interface `org.kde.krunner1` as
//! `org.zeroos.ZeroAIRunner` at `/runner` (design: zeroos-krunner-zeroai.md, OS-76). Takes no
//! options; exits 0 after 5 minutes without a call (D-Bus starts it again on the next query) and
//! 1 on a bus error. It runs no command and acts on nothing (AG-35, AG-06).

use std::collections::HashMap;
use std::process::ExitCode;
use std::sync::{Arc, Mutex};
use std::thread;
use std::time::{Duration, Instant};

use zbus::blocking::connection;
use zbus::interface;
use zbus::zvariant::{OwnedValue, Value};
use zeroos_krunner_zeroai::{IDLE_EXIT, idle_expired, matches_for};

const BUS_NAME: &str = "org.zeroos.ZeroAIRunner";
const OBJECT_PATH: &str = "/runner";
/// How often the idle check runs.
const IDLE_CHECK: Duration = Duration::from_secs(30);

/// One match on the wire: id, text, icon, category relevance, relevance, properties.
type RemoteMatch = (
    String,
    String,
    String,
    i32,
    f64,
    HashMap<String, OwnedValue>,
);

/// The D-Bus object; it keeps only the time of the last call, for the idle exit.
struct Runner {
    last_call: Arc<Mutex<Instant>>,
}

impl Runner {
    fn touch(&self) {
        if let Ok(mut last) = self.last_call.lock() {
            *last = Instant::now();
        }
    }
}

/// `Value` to `OwnedValue`; only plain strings and string lists are converted, which cannot fail.
fn owned(value: Value<'_>) -> OwnedValue {
    OwnedValue::try_from(value).expect("plain values convert")
}

#[interface(name = "org.kde.krunner1")]
impl Runner {
    /// The matches for one query: at most one, "ZeroAI unavailable", before P2.
    #[zbus(name = "Match")]
    fn match_query(&self, query: &str) -> Vec<RemoteMatch> {
        self.touch();
        matches_for(query)
            .into_iter()
            .map(|m| {
                let mut properties = HashMap::new();
                properties.insert("subtext".to_owned(), owned(Value::from(m.subtext)));
                // An empty list tells KRunner to show no actions for this match.
                properties.insert(
                    "actions".to_owned(),
                    owned(Value::from(Vec::<String>::new())),
                );
                (
                    m.id.to_owned(),
                    m.text.to_owned(),
                    m.icon.to_owned(),
                    m.category,
                    m.relevance,
                    properties,
                )
            })
            .collect()
    }

    /// No actions.
    fn actions(&self) -> Vec<(String, String, String)> {
        self.touch();
        Vec::new()
    }

    /// Choosing the match does nothing before P2 (V-SH52).
    fn run(&self, _match_id: &str, _action_id: &str) {
        self.touch();
    }

    /// End of a match session; nothing is kept, so nothing to clear.
    fn teardown(&self) {}

    /// Activation token before `Run`; unused, since nothing is opened.
    fn set_activation_token(&self, _token: &str) {}
}

/// Asks the bus daemon to answer `org.freedesktop.DBus.Peer.Ping`. Between KRunner's calls the
/// runner makes none and would never notice that its session bus is gone; the error makes it
/// exit 1, as a bus error should (zeroos-krunner-zeroai.md section 4).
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
    let last_call = Arc::new(Mutex::new(Instant::now()));
    let conn = connection::Builder::session()?
        .serve_at(
            OBJECT_PATH,
            Runner {
                last_call: Arc::clone(&last_call),
            },
        )?
        .name(BUS_NAME)?
        .build()?;
    loop {
        thread::sleep(IDLE_CHECK);
        ping_bus(&conn)?;
        let last = *last_call.lock().unwrap_or_else(|e| e.into_inner());
        if idle_expired(last, Instant::now(), IDLE_EXIT) {
            return Ok(());
        }
    }
}

fn main() -> ExitCode {
    match run() {
        Ok(()) => ExitCode::SUCCESS,
        Err(err) => {
            eprintln!("zeroos-krunner-zeroai: {err}");
            ExitCode::FAILURE
        }
    }
}
