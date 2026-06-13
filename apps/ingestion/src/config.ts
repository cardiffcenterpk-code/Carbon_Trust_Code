import { fileURLToPath } from 'node:url';
import { dirname, isAbsolute, resolve } from 'node:path';
import { configFromEnv as anchorConfigFromEnv, type AnchorConfig } from '@carbon-trust/anchor';

// Filesystem paths in the root .env (e.g. "./data/allprojects.csv") are written
// relative to the repo root, but `pnpm --filter` runs this worker with cwd set to
// apps/ingestion. Anchor relative paths to the repo root so they resolve the same
// regardless of which workspace launched the process. (src/config.ts -> ../../.. = root)
const REPO_ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '../../..');
function fromRepoRoot(p: string | undefined): string | undefined {
  if (!p) return p;
  return isAbsolute(p) ? p : resolve(REPO_ROOT, p);
}

export interface VerraSourceConfig {
  /** "file" reads a local CSV (great for first run with allprojects.csv); "http" fetches the live export. */
  projectsMode: 'file' | 'http';
  projectsFile?: string;
  projectsUrl?: string;
  transactionsMode: 'file' | 'http' | 'off';
  transactionsFile?: string;
  transactionsUrl?: string;
}

export interface BlobConfig {
  driver: 'local' | 's3';
  localDir: string;
  s3?: {
    endpoint?: string;
    region: string;
    bucket: string;
    accessKeyId: string;
    secretAccessKey: string;
  };
}

export interface IngestConfig {
  verra: VerraSourceConfig;
  blob: BlobConfig;
  anchor: AnchorConfig;
  cron: string;
}

export function loadConfig(env: NodeJS.ProcessEnv = process.env): IngestConfig {
  return {
    verra: {
      projectsMode: (env.VERRA_PROJECTS_MODE as 'file' | 'http') ?? 'file',
      projectsFile: fromRepoRoot(env.VERRA_PROJECTS_FILE ?? './data/allprojects.csv'),
      projectsUrl: env.VERRA_PROJECTS_URL,
      transactionsMode: (env.VERRA_TRANSACTIONS_MODE as 'file' | 'http' | 'off') ?? 'off',
      transactionsFile: fromRepoRoot(env.VERRA_TRANSACTIONS_FILE),
      transactionsUrl: env.VERRA_TRANSACTIONS_URL,
    },
    blob: {
      driver: (env.BLOB_DRIVER as 'local' | 's3') ?? 'local',
      localDir: fromRepoRoot(env.BLOB_LOCAL_DIR ?? './data/snapshots') as string,
      s3:
        env.BLOB_DRIVER === 's3'
          ? {
              endpoint: env.S3_ENDPOINT,
              region: env.S3_REGION ?? 'auto',
              bucket: env.S3_BUCKET ?? '',
              accessKeyId: env.S3_ACCESS_KEY_ID ?? '',
              secretAccessKey: env.S3_SECRET_ACCESS_KEY ?? '',
            }
          : undefined,
    },
    anchor: anchorConfigFromEnv(env),
    cron: env.INGEST_CRON ?? '0 */6 * * *', // every 6 hours
  };
}
