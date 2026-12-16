mod wulfperl_snapshot {
    include!(concat!(env!("OUT_DIR"), "/auto_aspect.rs"));
}
pub use wulfperl_snapshot::*;
