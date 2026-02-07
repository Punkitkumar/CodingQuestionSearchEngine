import json
import pandas as pd

def load_data():
    with open("data/problems.json") as f:
        data = json.load(f)
    return pd.DataFrame(data)

if __name__ == "__main__":
    df = load_data()
    print(df.head())
