use std::io::{self, Read};
use std::thread;

fn count(graph: &[Vec<bool>], start: usize, step: usize) -> u64 {
    let mut total = 0;
    for i in (start..graph.len()).step_by(step) {
        for j in i + 1..graph.len() {
            if graph[i][j] {
                for k in j + 1..graph.len() {
                    if graph[i][k] && graph[j][k] {
                        total += 1;
                    }
                }
            }
        }
    }
    total
}

fn solve(input: &str) -> Result<(), String> {
    let numbers: Vec<usize> = input.split_whitespace()
        .map(|s| s.parse().map_err(|_| format!("invalid integer: {s}")))
        .collect::<Result<_, _>>()?;
    if numbers.len() < 3 {
        return Err("expected n, m, workers and m edges".into());
    }
    let (n, m, requested) = (numbers[0], numbers[1], numbers[2]);
    if n > 500 || !(1..=64).contains(&requested) {
        return Err("n must be 0..500; workers must be 1..64".into());
    }
    if m > n.saturating_mul(n.saturating_sub(1)) / 2 || numbers.len() != 3 + 2 * m {
        return Err("wrong number of edges or input values".into());
    }
    let mut graph = vec![vec![false; n]; n];
    for edge in numbers[3..].chunks_exact(2) {
        let (a, b) = (edge[0], edge[1]);
        if a >= n || b >= n || a == b || graph[a][b] {
            return Err("edges must be distinct, without loops, with vertices 0..n-1".into());
        }
        graph[a][b] = true;
        graph[b][a] = true;
    }
    let workers = requested.min(n.max(1));
    let graph_ref = &graph;
    let parallel = thread::scope(|scope| {
        let handles: Vec<_> = (0..workers)
            .map(|w| scope.spawn(move || count(graph_ref, w, workers)))
            .collect();
        let mut total = 0;
        for handle in handles {
            total += handle.join().map_err(|_| "worker failed".to_string())?;
        }
        Ok::<u64, String>(total)
    })?;
    let sequential = count(&graph, 0, 1);
    if parallel != sequential {
        return Err("parallel and sequential results differ".into());
    }
    println!("workers={workers}");
    println!("triangles_parallel={parallel}");
    println!("triangles_sequential={sequential}");
    println!("match=true");
    Ok(())
}

fn main() {
    let mut input = String::new();
    let result = io::stdin().read_to_string(&mut input)
        .map_err(|e| e.to_string()).and_then(|_| solve(&input));
    if let Err(message) = result {
        eprintln!("error: {message}");
        std::process::exit(2);
    }
}
