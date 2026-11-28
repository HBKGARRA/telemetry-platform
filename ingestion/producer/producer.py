import polars as pl
import json
import argparse
import time
from datetime import datetime, timezone
SUBSET = "FD001"

df = pl.read_csv('data/cmapss/train_FD001.txt',separator = ' ', has_header=False)
df = df.select(df.columns[:26])
names = (
    ["unit_number", "cycle"] 
    + [f"op{i}" for i in range(1, 4)] 
    + [f"s{i}" for i in range(1, 22)]
)

df.columns= names
df = df.sort(["cycle", "unit_number"])

def row_to_event ( row ):
    event = {
    "machine_id": f"{SUBSET}-{row['unit_number']:04d}",
    "subset": SUBSET,
    "cycle": row['cycle'] ,
    "event_time":datetime.now(timezone.utc).isoformat() ,
    "settings":{f"op{i}": row[f"op{i}"] for i in range(1, 4)},
    "sensors": {f"s{i}": row[f"s{i}"] for i in range(1, 22)} }
    return( event )

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--rate", type=float, default=2.0, help="mensajes por segundo")
    args = parser.parse_args()

    for row in df.iter_rows(named=True):
        event = row_to_event(row)
        print(json.dumps(event))
        time.sleep(1 / args.rate)

if __name__ == "__main__":
    main()