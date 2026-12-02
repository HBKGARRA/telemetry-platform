import json
import argparse
import time
import os
import logging
import requests

from pathlib import Path
from datetime import datetime, timezone,date,timedelta
from dotenv import load_dotenv

ENDPOINT = "https://api.open-meteo.com/v1/forecast"
logger = logging.getLogger(__name__)

cities={"madrid":(40.4168, -3.7038),"barcelona": (41.3874, 2.1686),"sevilla":(37.3891, -5.9845),
        "valencia":(39.4699, -0.3763),"bilbao":(43.2630, -2.9350)}


def fetch_weather(lat,lon,day):
    params = {
        "latitude": lat,
        "longitude": lon,
        "hourly": "temperature_2m,relative_humidity_2m,precipitation,wind_speed_10m",
        "start_date": day,
        "end_date": day,
    }

    for attempt in range (3):
        try:
            response = requests.get(ENDPOINT, params=params, timeout=10)
            response.raise_for_status()
            return response.json()
        
        except requests.RequestException as e:
            if attempt == 2:
                raise
            logger.warning(f"Attempt {attempt + 1} failed: {e}")
            time.sleep(2**attempt)


def save_weather(city, day, data, output_dir):
    data["city"] = city
    data["fetched_at"] =datetime.now(timezone.utc).isoformat()

    path = Path(output_dir) / f"city={city}" / f"date={day}" / "weather.json"
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data))
    return path


def main():
    
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
    load_dotenv()
    output_dir = os.getenv("WEATHER_OUTPUT_DIR", "data/weather")

    parser = argparse.ArgumentParser()
    parser.add_argument("--days", type=int, default=1, help="...")
    args = parser.parse_args()

    total = 0
    for i in range(args.days):
        day = (date.today() + timedelta(days=i)).isoformat()
        for city, (lat, lon) in cities.items():
            data = fetch_weather(lat,lon , day)
            path = save_weather(city, day, data, output_dir)
            logger.info(f"Saved {path}")
            total += 1

    logger.info(f"Total files: {total}")

if __name__ == "__main__":
    main()