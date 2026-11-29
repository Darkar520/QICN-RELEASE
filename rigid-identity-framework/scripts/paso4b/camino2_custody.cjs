"use strict";
const fs = require("node:fs");
const path = require("node:path");
const crypto = require("node:crypto");
const { RECORD_TYPES, DRY_RUN } = require("../lib/campaign-provenance");
const { STANDALONE, TRUST_SCHEMA, signStage, readChain, blindView, requireBlindView } = require("./custody.cjs");
const { saveJson, loadJson } = require("./common.cjs");

const [action, root, role, keyfile] = process.argv.slice(2);
const sealed = path.join(root, "signed");
const blind = path.join(root, "blind");
if (action === "sign") {
  const secret = fs.readFileSync(keyfile);
  const keys = Object.fromEntries(RECORD_TYPES.map(name => {
    const seed = crypto.createHmac("sha256", secret).update("camino2/" + name).digest();
    return [name, crypto.createPrivateKey({ key: Buffer.concat([
      Buffer.from("302e020100300506032b657004220420","hex"), seed]), type:"pkcs8",format:"der" })];
  }));
  const prior = RECORD_TYPES.indexOf(role) - 1;
  if (prior >= 0) readChain(sealed, loadJson(root,"trust"), RECORD_TYPES[prior]);
  const time = new Date(Date.UTC(2026,10,29,0,0,RECORD_TYPES.indexOf(role))).toISOString();
  const head = signStage(sealed, role, keys[role], { campaign_id:"camino2-"+path.basename(root),
    origin:DRY_RUN,mode:STANDALONE }, time);
  if (role === "freeze") saveJson(root,"trust", {schema:TRUST_SCHEMA,freeze_record_sha256:head,
    legacy_freeze_sha256:null,role_public_keys:Object.fromEntries(RECORD_TYPES.map(name =>
      [name, crypto.createPublicKey(keys[name]).export({format:"pem",type:"spki"})]))});
  readChain(sealed,loadJson(root,"trust"),role);
  if (role === "acquisition") blindView(sealed,blind);
} else if (action === "blind") {
  requireBlindView(blind);
  readChain(blind,loadJson(root,"trust"),"acquisition",true);
} else if (action === "review") {
  readChain(sealed,loadJson(root,"trust"),"review");
} else throw Error("unknown custody action");
