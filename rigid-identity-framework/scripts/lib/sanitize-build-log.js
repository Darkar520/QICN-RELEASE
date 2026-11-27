"use strict";

function portablePath(value) {
  const normalized = value.replace(/\\/g, "/");
  const font = normalized.match(/(?:^|\/)(?:MiKTeX\/fonts|texmf(?:-dist)?\/fonts)\/(.+)$/i);
  return font ? `<TEXMF>/fonts/${font[1]}` : "<LOCAL_PATH>";
}

function sanitizeBuildLogTail(text) {
  // TeX wraps long angle-delimited font paths irrespective of path boundaries.
  const fonts = text.replace(/<([^<>]+)>/g, (token, content) => {
    const joined = content.replace(/\r?\n/g, "");
    return /^(?:[a-z]:[\\/]|\/(?:mnt|home|Users|usr|opt|var|tmp)\/)/i.test(joined)
      ? portablePath(joined) : token;
  });
  return fonts.replace(/(?<![\w./\\])(?:[a-z]:[\\/]|\/(?:mnt|home|Users|usr|opt|var|tmp)\/|OneDrive[\\/])[^<>"'`\r\n()\]]+/gi,
    value => portablePath(value.trimEnd()) + value.slice(value.trimEnd().length));
}

module.exports = { sanitizeBuildLogTail };
