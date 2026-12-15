import argparse
import getpass
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path


KEY = "Vigor.key"
CSR = "Vigor.certSigningRequest"
CERT = "distribution.cer"
P12 = "Vigor.p12"


def openssl():
    installed = shutil.which("openssl")
    if installed:
        return installed
    git = shutil.which("git")
    if git:
        bundled = Path(git).resolve().parents[1] / "usr/bin/openssl.exe"
        if bundled.is_file():
            return str(bundled)
    raise SystemExit("未找到 OpenSSL，请检查 Git for Windows 或 OpenSSL 的安装。")


def prepare(folder, action, password, email=None):
    folder.mkdir(parents=True, exist_ok=True)
    binary = openssl()
    if action == "csr":
        if not email or not re.fullmatch(r"[A-Za-z0-9_.+-]+@[A-Za-z0-9.-]+", email):
            raise SystemExit("请填写有效的邮箱地址。")
        outputs = (KEY, CSR)
    elif action == "p12":
        if not (folder / KEY).is_file() or not (folder / CERT).is_file():
            raise SystemExit(f"请先将 {CERT} 放入包含 {KEY} 的目录 {folder}")
        outputs = (P12,)
    else:
        raise SystemExit("请选择 csr 或 p12。")
    for name in outputs:
        if (folder / name).exists():
            raise SystemExit(f"已有 {name}，已停止以免覆盖。请检查 {folder}")
    with tempfile.TemporaryDirectory(dir=folder) as temp:
        work = Path(temp)
        if action == "csr":
            config = work / "openssl.cnf"
            config.write_text("[req]\ndistinguished_name = dn\n[dn]\n", encoding="ascii")
            subject = "/CN=Vigor Apple Distribution/emailAddress=" + email.replace("+", r"\+")
            subprocess.run([binary, "req", "-config", config, "-new", "-newkey", "rsa:2048", "-sha256", "-keyout", work / KEY,
                            "-out", work / CSR, "-subj", subject, "-passout", "stdin"],
                           input=password + b"\n", capture_output=True, check=True)
            subprocess.run([binary, "req", "-config", config, "-in", work / CSR, "-verify", "-noout"],
                           capture_output=True, check=True)
        else:
            subprocess.run([binary, "x509", "-inform", "DER", "-in", folder / CERT, "-out", work / "cert.pem"],
                           capture_output=True, check=True)
            subprocess.run([binary, "pkcs12", "-export", "-in", work / "cert.pem", "-inkey", folder / KEY,
                            "-out", work / P12, "-passin", "stdin", "-passout", "stdin",
                            "-keypbe", "PBE-SHA1-3DES", "-certpbe", "PBE-SHA1-3DES", "-macalg", "sha1", "-iter", "50000"],
                           input=(password + b"\n") * 2, capture_output=True, check=True)
            subprocess.run([binary, "pkcs12", "-in", work / P12, "-noout", "-passin", "stdin"],
                           input=password + b"\n", capture_output=True, check=True)
        for name in outputs:
            with (folder / name).open("xb") as target:
                target.write((work / name).read_bytes())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="在 Windows 本机准备 Vigor 分发证书，不上传任何文件。")
    parser.add_argument("action", choices=("csr", "p12"))
    args = parser.parse_args()
    if os.name != "nt" or not sys.stdin.isatty():
        raise SystemExit("请在 Windows 交互式终端运行。")
    folder = (Path(os.environ["LOCALAPPDATA"]) / "VigorSigning").resolve()
    if folder.is_relative_to(Path(__file__).resolve().parents[2]):
        raise SystemExit("签名文件不可保存在仓库内。")
    email = input("证书申请邮箱：").strip() if args.action == "csr" else None
    password = getpass.getpass("签名文件密码（创建 CSR 时自设，生成 P12 时沿用）：")
    if not re.fullmatch(r"[!-~]{16,128}", password):
        raise SystemExit("请用密码管理器生成 16 至 128 位可打印的英文字符、数字或符号，不含空格。")
    if args.action == "csr" and password != getpass.getpass("再次输入密码："):
        raise SystemExit("两次输入不一致。")
    try:
        prepare(folder, args.action, password.encode("ascii"), email)
    except (OSError, subprocess.CalledProcessError):
        raise SystemExit("生成失败。请检查 OpenSSL、目录权限、证书和私钥是否配套，以及密码是否正确。") from None
    print(f"已生成 {folder / (CSR if args.action == 'csr' else P12)}")
