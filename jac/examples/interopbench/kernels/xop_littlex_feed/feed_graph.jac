"""littleX feed provider (deterministic port of walker load_feed).

Ports the real littleX `load_feed` logic---fan in the viewer's own tweets plus
every followed profile's tweets, apply the optional search filter, and sort by
recency (created_at descending)---but seeds the social graph deterministically
from `seed` so the returned feed is byte-identical across the direct and RPC
twins and across repeated invocations. Node ids (jids) and wall-clock
timestamps, which the live walker carries, are replaced by deterministic
synthetic fields so the differential-identity oracle can compare digests.
Returns list[str] rather than TweetView objects so the projection serialises
over the sv->sv RPC boundary.
"""

def _lcg(x: int) -> int {
    return (x * 1103515245 + 12345) % 2147483648;
}


def:pub load_feed_canonical(seed: int, n_followees: int) -> list[str] {
    search_query: str = "";
    feed: list[str] = [];
    rng = seed;
    idx = 0;

    # viewer's own tweets (mirrors [my_profile-->[?:Tweet]])
    for _ in range(2) {
        rng = _lcg(rng);
        created_at = (rng % 1000000) * 1000 + idx;
        content = f"me tweet {rng % 1000}";
        feed.append(f"me|{created_at}|{content}");
        idx = idx + 1;
    }

    # followees' tweets (mirrors [my_profile->:Follow:->[?:Profile]]-->tweets)
    for _ in range(n_followees) {
        rng = _lcg(rng);
        author = rng % 100000;
        for _t in range(2) {
            rng = _lcg(rng);
            created_at = (rng % 1000000) * 1000 + idx;
            content = f"u{author} tweet {rng % 1000}";
            feed.append(f"u{author}|{created_at}|{content}");
            idx = idx + 1;
        }
    }

    # optional search filter (load_feed search_query path)
    if search_query {
        q = search_query.lower().strip();
        feed = [t for t in feed if q in t.lower()];
    }

    # sort by recency: created_at is the middle "|"-delimited field, unique
    feed.sort(key=lambda (t: str) { int(t.split("|")[1]); }, reverse=True);
    return feed;
}
