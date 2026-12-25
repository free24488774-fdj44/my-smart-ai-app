# AI Chat — Vercel FastAPI Backend + Flutter Android App

Complete monorepo with a serverless Python FastAPI backend for Vercel (`google-genai` SDK) and a dark-mode Flutter Android chat client built automatically via GitHub Actions.

## Project Structure

```text
.
├── .github/workflows/build-apk.yml   # Builds & uploads app-release.apk on push to main
├── .gitignore                        # Blocks .env, secrets, keystores, and build outputs
├── backend/
│   ├── api/index.py                  # FastAPI serverless entrypoint (/health, /chat)
│   ├── requirements.txt              # Python dependencies
│   ├── vercel.json                   # Vercel routing config
│   └── .env.example                  # Template for local environment variables
└── mobile/
    ├── lib/main.dart                 # Dark-mode chat UI (update apiBaseUrl here)
    ├── pubspec.yaml                  # Flutter dependencies (http, image_picker)
    └── android/                      # Android project configuration
```

## 1. Deploy the Backend to Vercel

1. Push this repository to GitHub.
2. In Vercel, click **Add New → Project** and import your GitHub repository.
3. Set **Root Directory** to `backend`.
4. Under **Environment Variables**, add:
   - `GEMINI_API_KEY`: your Google AI Studio API key.
   - *(Optional)* `GEMINI_MODEL`: overrides the default `gemini-2.5-flash` model (useful if you want to pin a newer Gemini Flash model, since Google AI Studio has deprecated `gemini-2.5-flash` and auto-routes requests to its replacement).
5. Click **Deploy** and copy your Vercel URL (e.g., `https://your-app.vercel.app`).

### Endpoints

- `GET /health` → `{"status": "ok"}`
- `POST /chat`
  - Request JSON: `{"message": "Hello"}` (optional `"image": "<base64 or data URL>"` and optional `"image_mime_type": "image/jpeg"`)
  - Response JSON: `{"reply": "..."}`

### Run Backend Locally

```bash
cd backend
python -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env  # add your GEMINI_API_KEY
uvicorn api.index:app --reload
```

## 2. Configure the Flutter App

Open `mobile/lib/main.dart` and replace the URL on line 10:

```dart
const String apiBaseUrl = "https://YOUR-VERCEL-URL.vercel.app";
```

## 3. Build the Android APK via GitHub Actions

Push your changes to `main` (or trigger **Build Android APK** manually in the **Actions** tab). Once the workflow finishes, download `app-release-apk` from the run's **Artifacts** section and extract `app-release.apk`.

> **Note:** Attached images are automatically resized (`maxWidth`/`maxHeight: 1280`, quality `80`) and capped at 3 MB decoded so requests stay under Vercel's 4.5 MB serverless payload limit.
