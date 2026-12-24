import pino from 'pino';
import { mkdirSync, createWriteStream } from 'fs';
import { join } from 'path';
import { Transform } from 'stream';

const logsDir = join(process.cwd(), 'logs');
mkdirSync(logsDir, { recursive: true });

const LEVELS: Record<number, string> = { 10: 'TRACE', 20: 'DEBUG', 30: 'INFO ', 40: 'WARN ', 50: 'ERROR', 60: 'FATAL' };

function formatLine(raw: string): string {
  try {
    const obj = JSON.parse(raw) as Record<string, unknown>;
    const time = new Date(obj.time as number).toISOString().replace('T', ' ').replace('Z', '');
    const level = LEVELS[obj.level as number] ?? 'INFO ';
    const msg = (obj.msg as string) ?? '';

    // Skip the giant request/response log — just pull out method, url, status, ms
    if (obj.req && obj.res) {
      const req = obj.req as Record<string, unknown>;
      const res = obj.res as Record<string, unknown>;
      const method = req.method as string;
      const url = req.url as string;
      const status = res.statusCode as number;
      const ms = obj.responseTime as number;
      return `${time} | ${level} | ${method} ${url} → ${status} (${ms}ms)\n`;
    }

    // Extract extra fields (skip standard pino fields)
    const skip = new Set(['level', 'time', 'pid', 'hostname', 'msg', 'req', 'res', 'responseTime']);
    const extras = Object.entries(obj)
      .filter(([k]) => !skip.has(k))
      .map(([k, v]) => {
        if (k === 'err' && v && typeof v === 'object') {
          const e = v as Record<string, unknown>;
          const msg = e['message'] ?? e['type'] ?? '?';
          const stack = typeof e['stack'] === 'string' ? '\n  ' + (e['stack'] as string).split('\n').slice(0, 3).join('\n  ') : '';
          return `err="${msg}"${stack}`;
        }
        return `${k}=${typeof v === 'object' ? JSON.stringify(v) : v}`;
      })
      .join(' ');

    return `${time} | ${level} | ${msg}${extras ? '  ' + extras : ''}\n`;
  } catch {
    return raw + '\n';
  }
}

const prettyFile = new Transform({
  transform(chunk, _enc, cb) {
    const lines = chunk.toString().split('\n').filter(Boolean);
    for (const line of lines) this.push(formatLine(line));
    cb();
  },
});

prettyFile.pipe(createWriteStream(join(logsDir, 'app.log'), { flags: 'a' }));

export const logger = pino(
  { level: 'info' },
  pino.multistream([
    { stream: process.stdout },
    { stream: prettyFile },
  ]),
);
