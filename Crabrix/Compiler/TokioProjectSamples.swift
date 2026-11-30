import Foundation

/// Starter sources for the Tokio template. It pins the graph qualified on
/// device (docs/performance/2026-10-25-direct-emission.json), reduced to the
/// rt and sync features: a hand-built current-thread runtime, no macros.
enum TokioProjectSamples {
    static let dependencies = """
    tokio = { version = "=1.54.1", default-features = false, features = ["rt", "sync"] }
    """

    static let main = #"""
    use std::sync::{Arc, Mutex};

    use tokio::runtime::Builder;
    use tokio::sync::{mpsc, watch};
    use tokio::task::JoinSet;

    /// One unit of work a producer hands to the consumer.
    #[derive(Debug, Clone, Copy, PartialEq, Eq)]
    struct Job {
        producer: usize,
        sequence: usize,
    }

    /// What a pipeline run did, in the order it happened.
    #[derive(Debug, Default)]
    struct Report {
        trace: Vec<String>,
        accepted: usize,
        processed: usize,
    }

    type Trace = Arc<Mutex<Vec<String>>>;

    fn log(trace: &Trace, line: String) {
        trace.lock().unwrap().push(line);
    }

    fn main() {
        // Crabrix runs Tokio on one thread: build the runtime yourself and block
        // on it. #[tokio::main], timers and sockets are outside this profile.
        let runtime = Builder::new_current_thread()
            .build()
            .expect("a current-thread runtime");
        let report = runtime.block_on(run_pipeline(3, 4, 2, 5));
        for line in &report.trace {
            println!("{line}");
        }
        println!(
            "accepted {} · processed {} · nothing lost: {}",
            report.accepted,
            report.processed,
            report.accepted == report.processed
        );
    }

    /// Producers send jobs through a bounded channel. After `stop_after` jobs the
    /// consumer flips the shutdown flag: producers stop offering new work, and the
    /// consumer still drains every job the channel already accepted.
    async fn run_pipeline(
        producers: usize,
        jobs_each: usize,
        capacity: usize,
        stop_after: usize,
    ) -> Report {
        let trace: Trace = Arc::default();
        let (jobs, mut inbox) = mpsc::channel::<Job>(capacity);
        let (shutdown, shutdown_seen) = watch::channel(false);

        let consumer_trace = trace.clone();
        let consumer = tokio::spawn(async move {
            let mut processed = 0;
            // recv() returns None only after every sender is gone and the
            // buffer is empty, so this loop is the drain.
            while let Some(job) = inbox.recv().await {
                processed += 1;
                log(
                    &consumer_trace,
                    format!("  consumer  <- p{}#{}", job.producer, job.sequence),
                );
                if processed == stop_after {
                    log(&consumer_trace, "  consumer  shutdown requested".into());
                    let _ = shutdown.send(true);
                }
            }
            log(
                &consumer_trace,
                format!("  consumer  drained, {processed} jobs"),
            );
            processed
        });

        let mut workers = JoinSet::new();
        for producer in 1..=producers {
            let jobs = jobs.clone();
            let shutdown = shutdown_seen.clone();
            let trace = trace.clone();
            workers.spawn(async move {
                let mut accepted = 0;
                for sequence in 1..=jobs_each {
                    if *shutdown.borrow() {
                        log(&trace, format!("p{producer}  stops before #{sequence}"));
                        break;
                    }
                    if jobs.send(Job { producer, sequence }).await.is_err() {
                        break;
                    }
                    accepted += 1;
                    log(&trace, format!("p{producer}  -> #{sequence}"));
                    tokio::task::yield_now().await;
                }
                accepted
            });
        }
        // Only the producers may keep the channel open.
        drop(jobs);

        let mut accepted = 0;
        while let Some(result) = workers.join_next().await {
            accepted += result.expect("a producer task panicked");
        }
        let processed = consumer.await.expect("the consumer task panicked");
        let trace = std::mem::take(&mut *trace.lock().unwrap());
        Report {
            trace,
            accepted,
            processed,
        }
    }

    #[cfg(test)]
    mod tests {
        use super::*;

        fn run(producers: usize, jobs_each: usize, capacity: usize, stop_after: usize) -> Report {
            Builder::new_current_thread()
                .build()
                .unwrap()
                .block_on(run_pipeline(producers, jobs_each, capacity, stop_after))
        }

        #[test]
        fn without_shutdown_every_job_arrives() {
            let report = run(3, 4, 2, usize::MAX);
            assert_eq!(report.accepted, 12);
            assert_eq!(report.processed, 12);
        }

        #[test]
        fn shutdown_stops_producers_and_drains_accepted_jobs() {
            let report = run(3, 4, 2, 5);
            assert!(report.processed >= 5);
            assert!(report.processed < 12, "producers should stop early");
            assert_eq!(report.accepted, report.processed);
            assert!(
                report
                    .trace
                    .iter()
                    .any(|line| line.contains("stops before"))
            );
        }

        #[test]
        fn a_full_channel_applies_backpressure() {
            let report = run(1, 6, 1, usize::MAX);
            assert_eq!(report.processed, 6);
            assert!(report.trace.last().unwrap().contains("drained, 6 jobs"));
        }
    }

    """#

    /// Cargo.lock: tokio 1.54.1 and pin-project-lite 0.2.17.
    static func lockfile(name: String) -> String {
        #"""
        # This file is automatically @generated by Cargo.
        # It is not intended for manual editing.
        version = 4

        [[package]]
        name = "pin-project-lite"
        version = "0.2.17"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "a89322df9ebe1c1578d689c92318e070967d1042b512afbe49518723f4e6d5cd"

        [[package]]
        name = "tokio"
        version = "1.54.1"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "b52fd3255258d26fac7264ab5a76b53c13367136dc011d3d6ad4f8ed070396a3"
        dependencies = [
         "pin-project-lite",
        ]

        [[package]]
        name = "\#(name)"
        version = "0.1.0"
        dependencies = [
         "tokio",
        ]

        """#
    }
}
