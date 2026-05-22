const url = "https://gopolwcxcbmrxyyamuqv.supabase.co/rest/v1/targeting_nodes";
const key = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImdvcG9sd2N4Y2Jtcnh5eWFtdXF2Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzYyODI2NTUsImV4cCI6MjA5MTg1ODY1NX0.ufOqqo1DJsHgJODmjxH7p8ceoSZg02oyI5OrC0G1Pi0";

const headers = {
    "apikey": key,
    "Authorization": `Bearer ${key}`,
    "Content-Type": "application/json",
    "Prefer": "return=representation"
};

async function test() {
    console.log("1. Fetching targeting_nodes...");
    try {
        const response = await fetch(url, { headers });
        const data = await response.json();
        if (response.ok) {
            console.log(`Success! Fetched ${data.length} nodes.`);
            data.forEach(node => {
                console.log(`- ID: ${node.id}, Name: ${node.name}, Parent: ${node.parent_id}, Active: ${node.is_active}`);
            });
        } else {
            console.error(`HTTP Error: ${response.status}`, data);
        }
    } catch (e) {
        console.error("Error fetching:", e);
    }

    console.log("\n2. Trying to insert a test node...");
    try {
        const insertResponse = await fetch(url, {
            method: "POST",
            headers,
            body: JSON.stringify({
                name: "اختبار فئة رئيسية من نود",
                level: 0,
                display_order: 0,
                is_active: true
            })
        });
        const data = await insertResponse.json();
        if (insertResponse.ok) {
            console.log("Success! Inserted node:", data);
        } else {
            console.error(`HTTP Error inserting: ${insertResponse.status}`, data);
        }
    } catch (e) {
        console.error("Error inserting:", e);
    }
}

test();
