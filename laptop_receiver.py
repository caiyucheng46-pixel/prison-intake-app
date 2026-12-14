#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
体检 App 笔记本备份接收端。

用法：
    python3 laptop_receiver.py --port 8787 --out ./backup

App 医生端「配置 → 联网备份」里填：
    http://<笔记本局域网IP>:8787/sync

只接收元数据（配置、相册、会话、报告索引），不接收影像明文、不接收密钥。

医生对检查项目的修改会随备份写回项目资源文件（用 --project-config 指定），
下次重新编译 IPA 时这些修改会作为内置默认配置，换新设备也不会丢。
"""
import argparse
import json
import os
from datetime import datetime
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer


class Handler(BaseHTTPRequestHandler):
    out_dir = "./backup"
    project_config = None  # absolute path to bundled doctor-config.json, if set
    project_docs = None    # absolute path to bundled prison-documents.json, if set
    project_course_docs = None  # absolute path to bundled course-documents.json
    project_cult_docs = None    # absolute path to bundled cult-documents.json

    def do_GET(self):
        if self.path.startswith("/health"):
            body = b'{"ok":true}'
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
        else:
            self.send_response(404)
            self.end_headers()

    def do_POST(self):
        if not self.path.startswith("/sync"):
            self.send_response(404); self.end_headers(); return
        try:
            length = int(self.headers.get("Content-Length", 0))
            raw = self.rfile.read(length)
            packet = json.loads(raw.decode("utf-8"))

            device = packet.get("packet", {}).get("deviceID", "unknown")
            sent = packet.get("packet", {}).get("sentAt", "")
            stamp = datetime.now().strftime("%Y%m%d-%H%M%S")
            safe_device = "".join(c for c in device if c.isalnum() or c in "-_")[:40]

            folder = os.path.join(self.out_dir, safe_device)
            os.makedirs(folder, exist_ok=True)

            # Pretty-print the full packet.
            with open(os.path.join(folder, f"sync-{stamp}.json"), "w", encoding="utf-8") as f:
                json.dump(packet, f, ensure_ascii=False, indent=2)

            # Write the doctor's config back into the Xcode project as a bundled
            # resource, so a rebuilt IPA starts with these edits even on a new
            # device. The app still prefers its sandbox copy at runtime.
            if Handler.project_config and cfg and cfg.get("items"):
                try:
                    os.makedirs(os.path.dirname(Handler.project_config), exist_ok=True)
                    with open(Handler.project_config, "w", encoding="utf-8") as cf:
                        json.dump(cfg, cf, ensure_ascii=False, indent=2)
                    print(f"[OK] config written back to {Handler.project_config}")
                except Exception as ce:
                    print(f"[WARN] config write-back failed: {ce}")

            # Write edited prison documents back into the Xcode project source.
            if Handler.project_docs:
                docs = p.get("documents")
                if docs and (docs.get("rules") or docs.get("stages")):
                    try:
                        os.makedirs(os.path.dirname(Handler.project_docs), exist_ok=True)
                        with open(Handler.project_docs, "w", encoding="utf-8") as df:
                            json.dump(docs, df, ensure_ascii=False, indent=2)
                        print(f"[OK] prison documents written back to {Handler.project_docs}")
                    except Exception as de:
                        print(f"[WARN] document write-back failed: {de}")

            # Write edited course documents back into the Xcode source.
            if Handler.project_course_docs:
                cd = p.get("courseDocuments")
                if cd and (cd.get("lectureNotes") or cd.get("rules")):
                    try:
                        with open(Handler.project_course_docs, "w", encoding="utf-8") as cf:
                            json.dump(cd, cf, ensure_ascii=False, indent=2)
                        print(f"[OK] course documents written back to {Handler.project_course_docs}")
                    except Exception as ce:
                        print(f"[WARN] course document write-back failed: {ce}")

            # Write edited cult documents back into the Xcode source.
            if Handler.project_cult_docs:
                cd = p.get("cultDocuments")
                if cd and cd.get("gods"):
                    try:
                        with open(Handler.project_cult_docs, "w", encoding="utf-8") as cf:
                            json.dump(cd, cf, ensure_ascii=False, indent=2)
                        print(f"[OK] cult documents written back to {Handler.project_cult_docs}")
                    except Exception as ce:
                        print(f"[WARN] cult document write-back failed: {ce}")

            # Append a human-readable change log.
            p = packet.get("packet", {})
            cfg = p.get("config") or {}
            albums = p.get("albums") or []
            reports = p.get("reports") or []
            with open(os.path.join(folder, "changes.log"), "a", encoding="utf-8") as log:
                log.write(
                    f"{stamp} device={device} sentAt={sent} "
                    f"configVersion={cfg.get('version')} items={len(cfg.get('items', []))} "
                    f"albums={len(albums)} reports={len(reports)} (metadata only)\n"
                )

            print(f"[OK] backup from {device}: {len(albums)} albums, {len(reports)} reports (metadata only, no media/keys)")
            body = b'{"ok":true,"saved":true}'
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
        except Exception as e:
            body = json.dumps({"ok": False, "error": str(e)}).encode()
            self.send_response(500)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

    def log_message(self, fmt, *args):
        pass


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", type=int, default=8787)
    ap.add_argument("--out", default="./backup")
    ap.add_argument("--project-cult-docs", default=None,
                    help="path to bundle resource cult-documents.json")
    ap.add_argument("--project-course-docs", default=None,
                    help="path to bundle resource course-documents.json")
    ap.add_argument("--project-docs", default=None,
                    help="path to bundle resource prison-documents.json; writes management edits here")
    ap.add_argument("--project-config", default=None,
                    help="path to bundle resource TijianApp/doctor-config.json; writes doctor edits here")
    args = ap.parse_args()
    Handler.out_dir = os.path.abspath(args.out)
    if args.project_config:
        Handler.project_config = os.path.abspath(args.project_config)
    if args.project_docs:
        Handler.project_docs = os.path.abspath(args.project_docs)
    if args.project_course_docs:
        Handler.project_course_docs = os.path.abspath(args.project_course_docs)
    if args.project_cult_docs:
        Handler.project_cult_docs = os.path.abspath(args.project_cult_docs)
    os.makedirs(Handler.out_dir, exist_ok=True)
    srv = ThreadingHTTPServer(("0.0.0.0", args.port), Handler)
    print(f"Backup receiver listening on 0.0.0.0:{args.port}/sync -> {Handler.out_dir}")
    srv.serve_forever()


if __name__ == "__main__":
    main()
