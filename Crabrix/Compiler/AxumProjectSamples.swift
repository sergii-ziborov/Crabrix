import Foundation

/// Starter sources for the in-memory Axum template: exactly the dependency
/// set recorded in docs/performance/2026-10-25-axum.json.
enum AxumProjectSamples {
    static let dependencies = """
    axum = { version = "=0.8.9", default-features = false }
    tower = { version = "=0.5.2", default-features = false, features = ["util"] }
    tokio = { version = "=1.54.1", default-features = false, features = ["rt"] }
    """

    static let main = #"""
    use std::collections::HashMap;
    use std::sync::{Arc, Mutex};

    use axum::{
        Router,
        body::{Body, to_bytes},
        extract::{Path, State},
        http::{Method, Request, StatusCode},
        routing::get,
    };
    use tower::ServiceExt;

    /// Shared application state: task titles by id.
    type Tasks = Arc<Mutex<HashMap<u32, String>>>;

    fn app(tasks: Tasks) -> Router {
        Router::new()
            .route("/tasks", get(list_tasks))
            .route(
                "/tasks/{id}",
                get(show_task).put(create_task).delete(delete_task),
            )
            .with_state(tasks)
    }

    async fn list_tasks(State(tasks): State<Tasks>) -> String {
        let tasks = tasks.lock().unwrap();
        let mut ids: Vec<_> = tasks.keys().copied().collect();
        ids.sort();
        ids.iter()
            .map(|id| format!("{id}: {}", tasks[id]))
            .collect::<Vec<_>>()
            .join("\n")
    }

    async fn show_task(State(tasks): State<Tasks>, Path(id): Path<u32>) -> (StatusCode, String) {
        match tasks.lock().unwrap().get(&id) {
            Some(title) => (StatusCode::OK, title.clone()),
            None => (StatusCode::NOT_FOUND, format!("no task {id}")),
        }
    }

    async fn create_task(
        State(tasks): State<Tasks>,
        Path(id): Path<u32>,
        title: String,
    ) -> (StatusCode, String) {
        let title = title.trim();
        if title.is_empty() {
            return (StatusCode::BAD_REQUEST, "send a title in the body".into());
        }
        let mut tasks = tasks.lock().unwrap();
        if tasks.contains_key(&id) {
            return (StatusCode::CONFLICT, format!("task {id} already exists"));
        }
        tasks.insert(id, title.to_string());
        (StatusCode::CREATED, format!("created task {id}"))
    }

    async fn delete_task(State(tasks): State<Tasks>, Path(id): Path<u32>) -> (StatusCode, String) {
        match tasks.lock().unwrap().remove(&id) {
            Some(title) => (StatusCode::OK, format!("deleted {title}")),
            None => (StatusCode::NOT_FOUND, format!("no task {id}")),
        }
    }

    /// Sends one request straight into the router: no socket, no server.
    async fn send(app: &Router, method: Method, uri: &str, body: &str) -> (StatusCode, String) {
        let request = Request::builder()
            .method(method)
            .uri(uri)
            .body(Body::from(body.to_string()))
            .expect("a valid request");
        let response = app
            .clone()
            .oneshot(request)
            .await
            .expect("the router is infallible");
        let status = response.status();
        let bytes = to_bytes(response.into_body(), 64 * 1024)
            .await
            .expect("a small body");
        (status, String::from_utf8_lossy(&bytes).into_owned())
    }

    fn main() {
        // One thread, built by hand: #[tokio::main] and TCP listeners are not
        // part of the on-device profile. The same Router serves real HTTP with
        // axum::serve on a desktop.
        let runtime = tokio::runtime::Builder::new_current_thread()
            .build()
            .expect("a current-thread runtime");
        runtime.block_on(async {
            let app = app(Tasks::default());
            let requests = [
                (Method::PUT, "/tasks/1", "Write the router"),
                (Method::PUT, "/tasks/2", "Test it in memory"),
                (Method::PUT, "/tasks/1", "Duplicate"),
                (Method::GET, "/tasks/1", ""),
                (Method::GET, "/tasks/7", ""),
                (Method::DELETE, "/tasks/2", ""),
                (Method::GET, "/tasks", ""),
            ];
            for (method, uri, body) in requests {
                let label = format!("{method} {uri}");
                let (status, text) = send(&app, method, uri, body).await;
                println!("{label:<16} -> {status}");
                for line in text.lines() {
                    println!("{:<16}    {line}", "");
                }
            }
        });
    }

    #[cfg(test)]
    mod tests {
        use super::*;

        fn block_on<F: std::future::Future>(future: F) -> F::Output {
            tokio::runtime::Builder::new_current_thread()
                .build()
                .unwrap()
                .block_on(future)
        }

        #[test]
        fn create_then_read_a_task() {
            block_on(async {
                let app = app(Tasks::default());
                let (status, _) = send(&app, Method::PUT, "/tasks/3", "Ship it").await;
                assert_eq!(status, StatusCode::CREATED);
                let (status, body) = send(&app, Method::GET, "/tasks/3", "").await;
                assert_eq!(status, StatusCode::OK);
                assert_eq!(body, "Ship it");
            });
        }

        #[test]
        fn duplicate_ids_conflict_and_missing_ids_are_404() {
            block_on(async {
                let app = app(Tasks::default());
                send(&app, Method::PUT, "/tasks/1", "First").await;
                let (status, _) = send(&app, Method::PUT, "/tasks/1", "Again").await;
                assert_eq!(status, StatusCode::CONFLICT);
                let (status, _) = send(&app, Method::GET, "/tasks/9", "").await;
                assert_eq!(status, StatusCode::NOT_FOUND);
            });
        }

        #[test]
        fn a_non_numeric_id_is_rejected_by_the_extractor() {
            block_on(async {
                let app = app(Tasks::default());
                let (status, _) = send(&app, Method::GET, "/tasks/abc", "").await;
                assert_eq!(status, StatusCode::BAD_REQUEST);
            });
        }
    }

    """#

    /// Cargo.lock for the qualified 22-package graph. Desktop Cargo also lists
    /// inactive serde_derive entries; the iOS resolver does not select them.
    static func lockfile(name: String) -> String {
        #"""
        # This file is automatically @generated by Cargo.
        # It is not intended for manual editing.
        version = 4

        [[package]]
        name = "axum"
        version = "0.8.9"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "31b698c5f9a010f6573133b09e0de5408834d0c82f8d7475a89fc1867a71cd90"
        dependencies = [
         "axum-core",
         "bytes",
         "futures-util",
         "http",
         "http-body",
         "http-body-util",
         "itoa",
         "matchit",
         "memchr",
         "mime",
         "percent-encoding",
         "pin-project-lite",
         "serde_core",
         "sync_wrapper",
         "tower",
         "tower-layer",
         "tower-service",
        ]

        [[package]]
        name = "axum-core"
        version = "0.5.6"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "08c78f31d7b1291f7ee735c1c6780ccde7785daae9a9206026862dab7d8792d1"
        dependencies = [
         "bytes",
         "futures-core",
         "http",
         "http-body",
         "http-body-util",
         "mime",
         "pin-project-lite",
         "sync_wrapper",
         "tower-layer",
         "tower-service",
        ]

        [[package]]
        name = "bytes"
        version = "1.12.1"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "fc652a48c352aef3ea3aed32080501cf3ef6ed5da78602a020c991775b0aff04"

        [[package]]
        name = "futures-core"
        version = "0.3.34"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "92d699e522242e69e3003b94ecc1f960f3a5e015aa7c5d7486e65ad01dd94f5e"

        [[package]]
        name = "futures-task"
        version = "0.3.34"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "cd417de3d1d015fc3bfd2b1ea46dfc7bab72ef86f1cc7cc9c78e728b34a6d1fd"

        [[package]]
        name = "futures-util"
        version = "0.3.34"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "0d50a92467f8ba5dd6e3ee5d4bd04d73ab2e4e1c44474a0674821dfce14b79bc"
        dependencies = [
         "futures-core",
         "futures-task",
         "pin-project-lite",
         "slab",
        ]

        [[package]]
        name = "http"
        version = "1.5.0"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "918d3568bebf352712bc2ef3d46a8bcf1a75b373be6539de198e9105cbbf9ce0"
        dependencies = [
         "bytes",
         "itoa",
        ]

        [[package]]
        name = "http-body"
        version = "1.1.0"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "ca2a8f2913ee65f60facd6a5905613afaa448497a0230cc41ce022d93290bc2c"
        dependencies = [
         "bytes",
         "http",
        ]

        [[package]]
        name = "http-body-util"
        version = "0.1.5"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "23169fe34a5fbcdd3f3862e78fb9b6fccd5f02a6dc6f732547005d45631ce71c"
        dependencies = [
         "bytes",
         "futures-core",
         "http",
         "http-body",
         "pin-project-lite",
        ]

        [[package]]
        name = "itoa"
        version = "1.0.18"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "8f42a60cbdf9a97f5d2305f08a87dc4e09308d1276d28c869c684d7777685682"

        [[package]]
        name = "matchit"
        version = "0.8.4"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "47e1ffaa40ddd1f3ed91f717a33c8c0ee23fff369e3aa8772b9605cc1d22f4c3"

        [[package]]
        name = "memchr"
        version = "2.8.3"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "cf8baf1c55e62ffcace7a9f06f4bd9cd3f0c4beb022d3b367256b91b87513d98"

        [[package]]
        name = "mime"
        version = "0.3.17"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "6877bb514081ee2a7ff5ef9de3281f14a4dd4bceac4c09388074a6b5df8a139a"

        [[package]]
        name = "percent-encoding"
        version = "2.3.2"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "9b4f627cb1b25917193a259e49bdad08f671f8d9708acfd5fe0a8c1455d87220"

        [[package]]
        name = "pin-project-lite"
        version = "0.2.17"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "a89322df9ebe1c1578d689c92318e070967d1042b512afbe49518723f4e6d5cd"

        [[package]]
        name = "proc-macro2"
        version = "1.0.107"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "985e7ec9bb745e6ce6535b544d84d6cd6f7ad8bd711c398938ae983b91a766d9"
        dependencies = [
         "unicode-ident",
        ]

        [[package]]
        name = "quote"
        version = "1.0.47"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "1fbf4db142a473a8d80c26bbf18454ed458bf8d26c8219c331daecfdbd079001"
        dependencies = [
         "proc-macro2",
        ]

        [[package]]
        name = "serde_core"
        version = "1.0.229"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "67dca2c9c51e58a4791a4b1ed58308b39c64224d349a935ab5039aa360942a48"
        dependencies = [
         "serde_derive",
        ]

        [[package]]
        name = "serde_derive"
        version = "1.0.229"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "e7a5d71263a5a7d47b41f6b3f06ba276f10cc18b0931f1799f710578e2309348"
        dependencies = [
         "proc-macro2",
         "quote",
         "syn",
        ]

        [[package]]
        name = "slab"
        version = "0.4.12"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "0c790de23124f9ab44544d7ac05d60440adc586479ce501c1d6d7da3cd8c9cf5"

        [[package]]
        name = "syn"
        version = "3.0.10"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "4ae9ccbea3a7b0b09443036490c8f34a8b1b760fd345e5c0dae0aac718faea79"
        dependencies = [
         "proc-macro2",
         "quote",
         "unicode-ident",
        ]

        [[package]]
        name = "sync_wrapper"
        version = "1.0.2"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "0bf256ce5efdfa370213c1dabab5935a12e49f2c58d15e9eac2870d3b4f27263"

        [[package]]
        name = "tokio"
        version = "1.54.1"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "b52fd3255258d26fac7264ab5a76b53c13367136dc011d3d6ad4f8ed070396a3"
        dependencies = [
         "pin-project-lite",
        ]

        [[package]]
        name = "tower"
        version = "0.5.2"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "d039ad9159c98b70ecfd540b2573b97f7f52c3e8d9f8ad57a24b916a536975f9"
        dependencies = [
         "futures-core",
         "futures-util",
         "pin-project-lite",
         "sync_wrapper",
         "tower-layer",
         "tower-service",
        ]

        [[package]]
        name = "tower-layer"
        version = "0.3.3"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "121c2a6cda46980bb0fcd1647ffaf6cd3fc79a013de288782836f6df9c48780e"

        [[package]]
        name = "tower-service"
        version = "0.3.3"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "8df9b6e13f2d32c91b9bd719c00d1958837bc7dec474d94952798cc8e69eeec3"

        [[package]]
        name = "unicode-ident"
        version = "1.0.27"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "a2c754d6c33795a1c324727428e5a7dedb5b06195f9890bdbcba760d3e246563"

        [[package]]
        name = "\#(name)"
        version = "0.1.0"
        dependencies = [
         "axum",
         "tokio",
         "tower",
        ]

        """#
    }
}
