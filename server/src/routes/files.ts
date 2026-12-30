import { Router } from 'express';
import { storedFile } from '../modules/files/files.service.js';

// GET /server/uploads/:folder/:name — opens a partner's uploaded file (the full link saved
// in the DB's fileUrl). Also at /api/v1/files/… for links saved before 30 Dec. No login: the admin panel opens this link as it is. Privacy comes from
// the long random file name (48 hex characters, cannot be guessed) and the folder is never
// listed. Only names we created are served; anything else is 404.
const router = Router();

router.get('/:folder/:name', (req, res) => {
  const file = storedFile(req.params.folder, req.params.name);
  if (!file) {
    res.status(404).json({ error: { code: 'NOT_FOUND', message: 'File not found' } });
    return;
  }
  res.set({
    'Content-Type': file.contentType,
    'Content-Disposition': 'inline',
    // The admin panel is on another address: let its pages show the image.
    'Cross-Origin-Resource-Policy': 'cross-origin',
    'Cache-Control': 'private, max-age=86400',
    'X-Robots-Tag': 'noindex, nofollow',
  });
  // Our API's strict page rules would stop the browser's PDF viewer.
  res.removeHeader('Content-Security-Policy');
  res.sendFile(req.params.name, { root: file.dir, dotfiles: 'deny' }, (err) => {
    if (err && !res.headersSent) {
      res.status(404).json({ error: { code: 'NOT_FOUND', message: 'File not found' } });
    }
  });
});

export default router;
