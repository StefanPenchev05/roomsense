import { api, urlFor, type Operation, type Query } from '../contracts/api.ts'
import { defaults } from '../simulation/model.ts'
export const languages = ['cURL', 'JavaScript', 'TypeScript', 'Python', 'Rust', 'C++'] as const
export type Language = (typeof languages)[number]
export const auth = 'Authorization: Bearer YOUR_ROOMSENSE_API_KEY'
const key = 'ROOMSENSE_API_KEY'
export function snippet(lang: Language, id: Operation, q: Query = defaults(id)) {
  const url = urlFor(id, q)
  switch (lang) {
    case 'cURL':
      return `curl --fail-with-body --max-time ${api.limits.timeout} \\
  -H "Authorization: Bearer $ROOMSENSE_API_KEY" \\
  "${url}"`
    case 'JavaScript':
    case 'TypeScript':
      return `const key = process.env.ROOMSENSE_API_KEY;
if (!key) throw new Error("Missing key");
const res = await fetch(
  "${url}",
  {
    headers: { Authorization: "Bearer " + key },
    signal: AbortSignal.timeout(${api.limits.timeout * 1000})
  }
);
if (!res.ok) throw new Error(String(res.status));
const body${lang === 'TypeScript' ? ': unknown' : ''} = await res.json();
console.log(body);`
    case 'Python':
      return `import os
import requests

key = os.environ["${key}"]
response = requests.get(
    "${url}",
    headers={"Authorization": "Bearer " + key},
    timeout=${api.limits.timeout},
    allow_redirects=False,
)
response.raise_for_status()
print(response.json())`
    case 'Rust':
      return `use serde::Deserialize;

#[derive(Debug, Deserialize)]
struct Response {
    data: serde_json::Value,
}

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let key = std::env::var("${key}")?;
    let client = reqwest::blocking::Client::builder()
        .timeout(std::time::Duration::from_secs(${api.limits.timeout}))
        .build()?;
    let body: Response = client
        .get("${url}")
        .bearer_auth(key)
        .send()?
        .error_for_status()?
        .json()?;
    println!("{}", body.data);
    Ok(())
}`
    case 'C++':
      return `#include <curl/curl.h>
#include <cstdlib>
#include <string>

int main() {
  const char* key = std::getenv("${key}");
  if (!key || curl_global_init(CURL_GLOBAL_DEFAULT)) return 1;
  auto client = curl_easy_init();
  std::string auth = std::string("Authorization: Bearer ") + key;
  auto headers = curl_slist_append(nullptr, auth.c_str());
  CURLcode result = CURLE_FAILED_INIT;
  if (client && headers) {
    curl_easy_setopt(client, CURLOPT_URL,
      "${url}");
    curl_easy_setopt(client, CURLOPT_HTTPHEADER, headers);
    curl_easy_setopt(client, CURLOPT_TIMEOUT, ${api.limits.timeout}L);
    curl_easy_setopt(client, CURLOPT_FAILONERROR, 1L);
    result = curl_easy_perform(client);
  }
  curl_easy_cleanup(client);
  curl_slist_free_all(headers);
  curl_global_cleanup();
  return result == CURLE_OK ? 0 : 1;
}`
  }
}
const history = urlFor('history', { ...defaults('history'), metric: 'co2', limit: '5' })
export const pythonPages = `import os
import requests

url = "${history}"
key = os.environ["ROOMSENSE_API_KEY"]
headers = {"Authorization": "Bearer " + key}
params, rows = {}, []
while True:
    response = requests.get(url, headers=headers,
                            params=params, timeout=${api.limits.timeout})
    response.raise_for_status()
    page = response.json()
    rows.extend(page["data"])
    cursor = page["meta"]["next_cursor"]
    if cursor is None:
        break
    params["cursor"] = cursor
print(len(rows))`
export const jsPages = `const url = new URL("${history}");
const key = process.env.ROOMSENSE_API_KEY;
if (!key) throw new Error("Missing key");
const headers = { Authorization: "Bearer " + key };
const rows = [];
while (true) {
  const res = await fetch(url, {
    headers, signal: AbortSignal.timeout(${api.limits.timeout * 1000})
  });
  if (!res.ok) throw new Error(String(res.status));
  const page = await res.json();
  rows.push(...page.data);
  if (!page.meta.next_cursor) break;
  url.searchParams.set("cursor", page.meta.next_cursor);
}
console.table(rows);`
export const pandas =
  pythonPages +
  `

import pandas as pd

df = pd.DataFrame(rows)
if not df.empty:
    df["period_start"] = pd.to_datetime(df.period_start, utc=True)
    valid = df[df.quality == "valid"]
    print(valid.value.describe())
    df.to_csv("co2.csv", index=False)`
export const dashboard = snippet('JavaScript', 'latest').replace(
  'console.log(body);',
  `console.table(body.data.measurements.map(m => ({
  room: body.data.room_id,
  metric: m.metric, value: m.value, unit: m.unit,
  time: m.period_end ?? m.observed_at, quality: m.quality
})));`,
)
