import sys;
import time;
sv import from feed_graph { load_feed_canonical }


glob WARMUP_CALLS: int = 5,
     DEFAULT_N: int = 50,
     DEFAULT_CALLS: int = 20;


def run_feed(n: int, calls: int) -> int {
    checksum = 0;
    for call_no in range(calls) {
        feed = load_feed_canonical(call_no + 1, n);
        for row in feed {
            for ch in row {
                checksum = (checksum + ord(ch)) % 2147483648;
            }
        }
    }
    return checksum;
}


with entry {
    n = int(sys.argv[1]) if len(sys.argv) > 1 else DEFAULT_N;
    calls = int(sys.argv[2]) if len(sys.argv) > 2 else DEFAULT_CALLS;
    if n < 1 or calls < 1 {
        print("n and calls must be positive");
        sys.exit(2);
    }
    for _ in range(WARMUP_CALLS) {
        _ = run_feed(n, 1);
    }
    started = time.perf_counter_ns();
    checksum = run_feed(n, calls);
    elapsed = time.perf_counter_ns() - started;
    print(f"feed:{checksum}");
    print(f"m:per_call_ns={elapsed // calls}");
    print(f"ns={elapsed}");
}
