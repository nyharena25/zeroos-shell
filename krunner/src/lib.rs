//! The matching logic of `zeroos-krunner-zeroai`, the ZeroAI KRunner runner. Before P2 a query
//! addressed to Zero gets one fixed "ZeroAI unavailable" match and every other query gets none,
//! so KRunner's own runners answer it (AG-35, AG-132, OS-76). The binary (`main.rs`) serves this
//! over KRunner's D-Bus runner interface `org.kde.krunner1`.
//!
//! Design: `ZeroOS/docs/os/components/zeroos-krunner-zeroai.md`, sections 1, 2, 4 and 9.

use std::time::{Duration, Instant};

/// The id of the only match before P2; `Run` receives it back and does nothing.
pub const UNAVAILABLE_ID: &str = "zeroai-unavailable";

/// How long the service stays up without a call before it exits (design section 11).
pub const IDLE_EXIT: Duration = Duration::from_secs(5 * 60);

/// KRunner's "moderate" category relevance (`KRunner::QueryMatch::CategoryRelevance`).
pub const CATEGORY_MODERATE: i32 = 50;

/// One match as KRunner shows it.
#[derive(Debug, Clone, PartialEq)]
pub struct MatchSpec {
    /// Id passed back to `Run`.
    pub id: &'static str,
    /// The match's main line.
    pub text: &'static str,
    /// The match's second line.
    pub subtext: &'static str,
    /// Icon name from the icon theme.
    pub icon: &'static str,
    /// KRunner category relevance.
    pub category: i32,
    /// Relevance within the category, 0 to 1.
    pub relevance: f64,
}

/// True when `query` is addressed to Zero before P2: its first word is `zero` in any letter case
/// and at least one more word follows (design section 2, trigger rule).
pub fn addressed_to_zero(query: &str) -> bool {
    let mut words = query.split_whitespace();
    matches!(words.next(), Some(first) if first.eq_ignore_ascii_case("zero"))
        && words.next().is_some()
}

/// The matches for one query: the fixed "ZeroAI unavailable" match for a query addressed to
/// Zero, nothing otherwise (design section 9). Nothing about the query is kept.
pub fn matches_for(query: &str) -> Vec<MatchSpec> {
    if !addressed_to_zero(query) {
        return Vec::new();
    }
    vec![MatchSpec {
        id: UNAVAILABLE_ID,
        text: "ZeroAI unavailable",
        subtext: "Zero's core arrives in phase P2",
        icon: "zeroai-logo",
        category: CATEGORY_MODERATE,
        relevance: 1.0,
    }]
}

/// True when the service has been idle for `limit` or longer since `last_call`.
pub fn idle_expired(last_call: Instant, now: Instant, limit: Duration) -> bool {
    now.saturating_duration_since(last_call) >= limit
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn queries_addressed_to_zero_match_once() {
        for q in [
            "zero test",
            "Zero hello world",
            "ZERO   summarise my notes",
            "  zero x",
        ] {
            let m = matches_for(q);
            assert_eq!(m.len(), 1, "{q:?}");
            assert_eq!(m[0].id, UNAVAILABLE_ID);
            assert_eq!(m[0].text, "ZeroAI unavailable");
        }
    }

    #[test]
    fn other_queries_get_no_match() {
        for q in [
            "zero",
            "zero ",
            "firefox",
            "zeroes are fine",
            "",
            "  ",
            "hello zero there",
        ] {
            assert!(matches_for(q).is_empty(), "{q:?}");
        }
    }

    #[test]
    fn idle_limit() {
        let start = Instant::now();
        assert!(!idle_expired(
            start,
            start + Duration::from_secs(299),
            IDLE_EXIT
        ));
        assert!(idle_expired(start, start + IDLE_EXIT, IDLE_EXIT));
        assert!(!idle_expired(
            start + Duration::from_secs(1),
            start,
            IDLE_EXIT
        ));
    }
}
