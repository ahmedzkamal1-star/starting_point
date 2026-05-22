import urllib.request
import urllib.error
import json

url = "https://gopolwcxcbmrxyyamuqv.supabase.co/rest/v1/targeting_nodes"
key = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImdvcG9sd2N4Y2Jtcnh5eWFtdXF2Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzYyODI2NTUsImV4cCI6MjA5MTg1ODY1NX0.ufOqqo1DJsHgJODmjxH7p8ceoSZg02oyI5OrC0G1Pi0"

headers = {
    "apikey": key,
    "Authorization": f"Bearer {key}",
    "Content-Type": "application/json",
    "Prefer": "return=representation"
}

# 1. Fetch
print("1. Fetching targeting_nodes...")
req = urllib.request.Request(url, headers=headers)
try:
    with urllib.request.urlopen(req) as response:
        data = json.loads(response.read().decode())
        print(f"Success! Fetched {len(data)} nodes.")
        for node in data:
            print(f"- ID: {node.get('id')}, Name: {node.get('name')}, Parent: {node.get('parent_id')}, Active: {node.get('is_active')}")
except urllib.error.HTTPError as e:
    print(f"HTTP Error: {e.code} - {e.read().decode()}")
except Exception as e:
    print(f"Error: {e}")

# 2. Insert test
print("\n2. Trying to insert a test node...")
test_data = json.dumps({
    "name": "اختبار فئة رئيسية من بايثون",
    "level": 0,
    "display_order": 0,
    "is_active": True
}).encode('utf-8')

req_insert = urllib.request.Request(url, data=test_data, headers=headers, method="POST")
try:
    with urllib.request.urlopen(req_insert) as response:
        data = json.loads(response.read().decode())
        print("Success! Inserted node:")
        print(data)
except urllib.error.HTTPError as e:
    print(f"HTTP Error on insert: {e.code} - {e.read().decode()}")
except Exception as e:
    print(f"Error inserting: {e}")
