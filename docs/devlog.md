## 2026-11-28 (plan: Mon 30 Nov) — Producer v1
- Done: producer reads train_FD001 with Polars (the file has two empty trailing columns I had to drop), builds one JSON event per row with `row_to_event`, and prints them at a configurable rate (`--rate`, using argparse and sleep).
- Hard part: understanding the argparse + main flow, and realising the dataset is ordered engine by engine, not by time.
- Decision: events are emitted sorted by cycle and then by engine so it looks like a fleet running at once, and `event_time` is the real send time so latency can be measured later.