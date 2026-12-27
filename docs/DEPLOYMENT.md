# Deployment Guide (NeonDB + Render + Vercel / Netlify)

## Step 1: PostgreSQL on NeonDB (Free Tier)

1. Create a free project at [https://neon.tech](https://neon.tech).
2. Copy the connection string (it looks like `postgresql://user:pass@ep-xxx.region.aws.neon.tech/neondb?sslmode=require`).
3. Ensure the driver prefix for SQLAlchemy is `postgresql+psycopg2://...` (the backend `config.py` also auto-normalizes `postgres://` and `postgresql://` to `postgresql+psycopg2://`).

## Step 2: FastAPI Backend on Render (Free Tier)

1. Push this repository to GitHub.
2. Create a new **Web Service** on [https://render.com](https://render.com) connected to your GitHub repo.
   - Or use the included `backend/render.yaml` Blueprint.
   - **Root Directory:** `backend`
   - **Build Command:** `pip install -r requirements.txt`
   - **Start Command:** `uvicorn app.main:app --host 0.0.0.0 --port $PORT`
3. Set Environment Variables:
   - `DATABASE_URL`: your NeonDB connection string
   - `JWT_SECRET_KEY`: generate with `python -c "import secrets; print(secrets.token_hex(32))"`
   - `ACCESS_TOKEN_EXPIRE_MINUTES`: `60`
   - `ALLOWED_ORIGINS`: `https://your-flutter-app.vercel.app,http://localhost:3000`
   - `ENVIRONMENT`: `production`
4. Run the seed script once (via Render Shell or locally pointing `DATABASE_URL` to NeonDB):
   ```bash
   python -m app.db.seed
   ```
5. Verify `https://<your-render-url>.onrender.com/health` returns `{"status": "ok"}`.

## Step 3: Flutter Web Frontend on Vercel or Netlify

### Option A: Build locally and deploy to Vercel / Netlify
```bash
cd frontend
flutter pub get
flutter build web --release --dart-define=API_BASE_URL=https://<your-render-url>.onrender.com/api/v1
```
Deploy the generated `frontend/build/web` directory:
- **Vercel CLI:** `cd build/web && vercel --prod`
- **Netlify Drop:** Drag & drop `frontend/build/web` onto [https://app.netlify.com/drop](https://app.netlify.com/drop)

### Option B: Post-Deploy Checklist
- [ ] Open the live Flutter URL in an incognito window.
- [ ] Log in as Admin → create a test user/class → verify persistence after page refresh.
- [ ] Log in as Teacher → mark attendance & add grade for assigned class.
- [ ] Log in as Student → verify attendance & grade appear accurately.
- [ ] Confirm cross-role URL navigation (e.g., Student navigating to `/#/admin`) redirects back to `/#/student`.
- [ ] Confirm `ALLOWED_ORIGINS` on Render matches the exact live frontend URL (no trailing slash).
