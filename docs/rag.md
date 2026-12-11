# Chatbot vocabulary

`GET /rag.json` (and `GET /rag`) returns the names a chatbot may use:

```json
{ "interests": ["Electronics", "Laser cutting"], "training_topics": ["Laser cutting"] }
```

Interests are approved names only. Suggestions still awaiting review are left out. Training topics are only those offered to members. Signed-in members can open the URL with no extra credential.

## Turning machine access on

Generate a token and set it on the **web** container:

```bash
openssl rand -hex 32
```

```bash
RAG_TOKEN=<the value>
```

Unset or blank, the endpoint stays login-only. To rotate the token, change the variable and restart. Nothing is stored in the database.

## Authentication

Either of these works when `RAG_TOKEN` is set:

```bash
curl "https://members.example.com/rag.json?token=$RAG_TOKEN"
curl -H "Authorization: Bearer $RAG_TOKEN" https://members.example.com/rag.json
```

If both are sent, both must be the secret.

| Response | Meaning |
| --- | --- |
| 200 | The vocabulary, `application/json`, with `Cache-Control: no-store`. |
| 302 | No token was sent and nobody is signed in. A browser is sent to the login page. |
| 401 | A token was sent and it does not match. A signed-in session does not override a wrong token. |
| 429 | More than 60 requests in a minute from one address, counted before the token is checked. |

The secret is compared only on this endpoint. It does not sign anyone in, and it is not accepted by `/metrics`, `/api/v1`, or any other page. `METRICS_TOKEN` and member API tokens are not accepted here.

Rails filters `token` out of its own request log. A reverse proxy that logs the raw query string will still record `?token=`. Prefer the header if those logs are kept. Send the token only over HTTPS.
