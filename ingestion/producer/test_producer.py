from producer import row_to_event
from datetime import datetime

def test_row_to_event():
    row = {"unit_number": 42, "cycle": 7}
    row.update({f"op{i}": 0.5 for i in range(1, 4)})
    row.update({f"s{i}": float(i) for i in range(1, 22)})

    event = row_to_event(row)

    assert event["machine_id"] == "FD001-0042"
    assert event["subset"] == "FD001"
    assert event["cycle"] == 7
    assert len(event["settings"]) == 3
    assert len(event["sensors"]) == 21
    assert event["sensors"]["s5"] == 5.0

    parsed = datetime.fromisoformat(event["event_time"])
    assert parsed.tzinfo is not None