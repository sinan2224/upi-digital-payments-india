"""Flatten PhonePe Pulse JSON files into tidy Parquet tables."""

import json
from pathlib import Path
import pandas as pd

# Project paths
PROJECT_ROOT = Path(__file__).resolve().parent.parent
RAW_DATA_DIR = PROJECT_ROOT / "data" / "raw" / "data"
PROCESSED_DIR = PROJECT_ROOT / "data" / "processed"


def standardize_name(raw_name: str, is_district: bool = False) -> str:
    """Standardize state/district names (title case, fix '&' and hyphens)."""
    name = raw_name.strip().lower()
    if is_district and name.endswith(" district"):
        name = name[: -len(" district")].strip()

    # Replace hyphens with spaces and '&' with 'and' for consistent map matching
    name = name.replace("-", " ").replace("&", " and ")

    # Collapse extra spaces and title-case words (keep 'and' lowercase)
    words = name.split()
    return " ".join("and" if w == "and" else w.capitalize() for w in words)


def iter_quarter_files(base_dir: Path):
    """Yield (year, quarter, json_path) for YYYY/Q.json files inside base_dir."""
    for year_dir in sorted(base_dir.iterdir()):
        if not year_dir.is_dir() or not year_dir.name.isdigit():
            continue
        year = int(year_dir.name)
        for q_file in sorted(year_dir.glob("*.json")):
            quarter = int(q_file.stem)
            yield year, quarter, q_file


def load_json(path: Path) -> dict:
    """Read a JSON file and return its 'data' object."""
    with path.open("r", encoding="utf-8") as f:
        return json.load(f).get("data") or {}


def flatten_aggregated_transactions() -> tuple[pd.DataFrame, pd.DataFrame]:
    """Flatten national and state-level transaction counts by payment category."""
    tx_root = RAW_DATA_DIR / "aggregated" / "transaction" / "country" / "india"

    # 1. National category counts
    national_rows = []
    for year, quarter, q_file in iter_quarter_files(tx_root):
        data = load_json(q_file)
        for item in data.get("transactionData") or []:
            count = item["paymentInstruments"][0]["count"]
            national_rows.append(
                {
                    "year": year,
                    "quarter": quarter,
                    "category": item["name"],
                    "count": int(count),
                }
            )

    # 2. State category counts
    state_rows = []
    state_root = tx_root / "state"
    for state_dir in sorted(state_root.iterdir()):
        if not state_dir.is_dir():
            continue
        state_name = standardize_name(state_dir.name)
        for year, quarter, q_file in iter_quarter_files(state_dir):
            data = load_json(q_file)
            for item in data.get("transactionData") or []:
                count = item["paymentInstruments"][0]["count"]
                state_rows.append(
                    {
                        "state": state_name,
                        "year": year,
                        "quarter": quarter,
                        "category": item["name"],
                        "count": int(count),
                    }
                )

    return pd.DataFrame(national_rows), pd.DataFrame(state_rows)


def flatten_map_transactions() -> tuple[pd.DataFrame, pd.DataFrame, list[dict]]:
    """Flatten state and district transaction totals (count and amount)."""
    map_root = RAW_DATA_DIR / "map" / "transaction" / "hover" / "country" / "india"
    state_rows = []
    district_rows = []
    geo_records = []

    # 1. State totals (count + amount)
    for year, quarter, q_file in iter_quarter_files(map_root):
        data = load_json(q_file)
        for item in data.get("hoverDataList") or []:
            raw_state = item["name"]
            clean_state = standardize_name(raw_state)
            metric = item["metric"][0]
            state_rows.append(
                {
                    "state": clean_state,
                    "year": year,
                    "quarter": quarter,
                    "count": int(metric["count"]),
                    "amount": float(metric["amount"]),
                }
            )
            geo_records.append(
                {
                    "level": "state",
                    "raw_state_folder": raw_state.replace(" & ", "-&-").replace(" ", "-"),
                    "raw_hover_name": raw_state,
                    "state": clean_state,
                    "district": None,
                }
            )

    # 2. District totals (count + amount)
    state_root = map_root / "state"
    for state_dir in sorted(state_root.iterdir()):
        if not state_dir.is_dir():
            continue
        raw_folder = state_dir.name
        clean_state = standardize_name(raw_folder)
        for year, quarter, q_file in iter_quarter_files(state_dir):
            data = load_json(q_file)
            for item in data.get("hoverDataList") or []:
                raw_district = item["name"]
                clean_district = standardize_name(raw_district, is_district=True)
                metric = item["metric"][0]
                district_rows.append(
                    {
                        "state": clean_state,
                        "district": clean_district,
                        "year": year,
                        "quarter": quarter,
                        "count": int(metric["count"]),
                        "amount": float(metric["amount"]),
                    }
                )
                geo_records.append(
                    {
                        "level": "district",
                        "raw_state_folder": raw_folder,
                        "raw_hover_name": raw_district,
                        "state": clean_state,
                        "district": clean_district,
                    }
                )

    return pd.DataFrame(state_rows), pd.DataFrame(district_rows), geo_records


def flatten_users() -> tuple[pd.DataFrame, pd.DataFrame, pd.DataFrame]:
    """Flatten cumulative registered users at national, state, and district levels."""
    agg_root = RAW_DATA_DIR / "aggregated" / "user" / "country" / "india"
    map_root = RAW_DATA_DIR / "map" / "user" / "hover" / "country" / "india"

    # 1. National registered users
    national_rows = []
    for year, quarter, q_file in iter_quarter_files(agg_root):
        data = load_json(q_file)
        reg = (data.get("aggregated") or {}).get("registeredCount")
        if reg is not None:
            national_rows.append(
                {
                    "year": year,
                    "quarter": quarter,
                    "registered_users": int(reg),
                }
            )

    # 2. State registered users
    state_rows = []
    for year, quarter, q_file in iter_quarter_files(map_root):
        data = load_json(q_file)
        for raw_state, metrics in (data.get("hoverData") or {}).items():
            state_rows.append(
                {
                    "state": standardize_name(raw_state),
                    "year": year,
                    "quarter": quarter,
                    "registered_users": int(metrics["registeredCount"]),
                }
            )

    # 3. District registered users
    district_rows = []
    state_root = map_root / "state"
    for state_dir in sorted(state_root.iterdir()):
        if not state_dir.is_dir():
            continue
        clean_state = standardize_name(state_dir.name)
        for year, quarter, q_file in iter_quarter_files(state_dir):
            data = load_json(q_file)
            for raw_district, metrics in (data.get("hoverData") or {}).items():
                district_rows.append(
                    {
                        "state": clean_state,
                        "district": standardize_name(raw_district, is_district=True),
                        "year": year,
                        "quarter": quarter,
                        "registered_users": int(metrics["registeredCount"]),
                    }
                )

    return (
        pd.DataFrame(national_rows),
        pd.DataFrame(state_rows),
        pd.DataFrame(district_rows),
    )


def main() -> None:
    PROCESSED_DIR.mkdir(parents=True, exist_ok=True)

    print("Flattening aggregated category transactions...")
    nat_cat_df, state_cat_df = flatten_aggregated_transactions()

    print("Flattening state and district transaction totals...")
    state_tx_df, dist_tx_df, geo_records = flatten_map_transactions()

    print("Flattening registered users...")
    nat_user_df, state_user_df, dist_user_df = flatten_users()

    # Build a unique geo-mapping table for map visualizations (e.g., Power BI / GeoJSON)
    geo_df = (
        pd.DataFrame(geo_records)
        .drop_duplicates()
        .sort_values(["level", "state", "district"], na_position="first")
        .reset_index(drop=True)
    )

    outputs = {
        "national_transactions_category.parquet": nat_cat_df,
        "state_transactions_category.parquet": state_cat_df,
        "state_transactions.parquet": state_tx_df,
        "district_transactions.parquet": dist_tx_df,
        "national_users.parquet": nat_user_df,
        "state_users.parquet": state_user_df,
        "district_users.parquet": dist_user_df,
        "geo_name_mapping.parquet": geo_df,
    }

    for filename, df in outputs.items():
        out_path = PROCESSED_DIR / filename
        df.to_parquet(out_path, index=False)
        print(f"Saved {filename}: {len(df):,} rows -> {out_path}")


if __name__ == "__main__":
    main()
