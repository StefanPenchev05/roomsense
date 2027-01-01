use crate::state::AppState;
use tokio::time::{MissedTickBehavior, interval};

pub async fn run_background_worker(state: AppState) {
    tracing::info!("background worker started");
    let mut timer = interval(state.config.auth().cleanup_interval());
    timer.set_missed_tick_behavior(MissedTickBehavior::Skip);
    timer.tick().await;
    loop {
        tokio::select! {
            _=state.shutdown_token.cancelled()=>break,
            _=timer.tick()=>{
                if let Ok(services)=state.services() {
                    match services.identity.cleanup().await {
                        Ok(count)=>tracing::info!(count,"expired credentials removed"),
                        Err(reason)=>tracing::warn!(%reason,"credential cleanup failed"),
                    }
                }
            }
        }
    }
    tracing::info!("background worker stopped");
}
