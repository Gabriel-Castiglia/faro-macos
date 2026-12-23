//
// Release.swift
// Faro for macOS: how much of your Claude plan is left, on every computer you use.
//
// Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
// Date: December 14, 2026
// SPDX-License-Identifier: GPL-2.0-only
//
// New versions: comparing version numbers, reading GitHub's answer about the latest release,
// the name of the file of a version, and the author's signature of it (ECDSA P-256 with
// SHA-256, the same two keys as the Windows and Linux versions, each kept on one of the
// author's computers).
//

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
#if canImport(CryptoKit)
import CryptoKit
#endif

/// X||Y of the author's P-256 public keys, in base64: the author's PC and the author's Mac.
let releaseKeys = [
    "A6RpVoY34Wts4tIWkpmbD8BsdZrjb8GXnlS79HO90GfcAPr+dCWy96twq4qxdU8uWPDcJmgyp1UJIc2hLUbEiw==",
    "NE/n9pyImBDUa2NzbD1Yj1H8sVFtEyS4ohI5rWthYucqnl/jJLAin9GpIB6+HC0LCNDGPLx4CF8Crp77+6123g==",
]

public struct Release {
    public var tag: String
    public var page: String
    public var assets: [String: String]     // file name -> download URL

    public var version: String { tag.hasPrefix("v") || tag.hasPrefix("V") ? String(tag.dropFirst()) : tag }
}

/// "1.2.3", "1.2": two to four numbers separated by dots, nothing else (no sign), as in the
/// Linux and Windows versions.
public func versionValid(_ s: String) -> Bool {
    let parts = s.split(separator: ".", omittingEmptySubsequences: false)
    return parts.count >= 2 && parts.count <= 4 && parts.allSatisfy {
        !$0.isEmpty && $0.count <= 6 && $0.unicodeScalars.allSatisfy { $0.value >= 48 && $0.value <= 57 }
    }
}

/// Compares as numbers, a missing part being 0: "1.10.0" > "1.9.9", "1.0.0" == "1.0".
public func versionCmp(_ a: String, _ b: String) -> Int {
    let x = a.split(separator: ".").map { Int($0) ?? 0 }, y = b.split(separator: ".").map { Int($0) ?? 0 }
    for k in 0..<max(x.count, y.count) {
        let p = k < x.count ? x[k] : 0, q = k < y.count ? y[k] : 0
        if p != q { return p < q ? -1 : 1 }
    }
    return 0
}

/// A tag ("v1.3.0" or "1.3.0") newer than `mine`; garbage is never newer.
public func versionNewer(_ tag: String, _ mine: String) -> Bool {
    let v = tag.hasPrefix("v") || tag.hasPrefix("V") ? String(tag.dropFirst()) : tag
    return versionValid(v) && versionCmp(v, mine) > 0
}

/// GitHub's JSON of one release.
public func releaseParse(_ data: Data) -> Release? {
    guard let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let tag = o["tag_name"] as? String else { return nil }
    var assets: [String: String] = [:]
    for case let a as [String: Any] in (o["assets"] as? [Any] ?? []) {
        if let n = a["name"] as? String, let u = a["browser_download_url"] as? String { assets[n] = u }
    }
    return Release(tag: tag, page: o["html_url"] as? String ?? "https://" + FaroVersion.repoPage + "/releases/latest",
                   assets: assets)
}

/// The file of a version, as tools/make_app.sh names it: one for both kinds of Mac.
public func appAssetName(_ version: String) -> String { "Faro-\(version)-macOS.zip" }

/// A GET that waits at most `seconds`; the body, or an error in words.
public func httpGet(_ url: String, seconds: Double = 30) -> Result<Data, Error> {
    guard let u = URL(string: url) else { return .failure(URLError(.badURL)) }
    var rq = URLRequest(url: u, timeoutInterval: seconds)
    rq.setValue("Faro/" + FaroVersion.string + " (macOS)", forHTTPHeaderField: "User-Agent")
    rq.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
    let sem = DispatchSemaphore(value: 0)
    let result = Box<Result<Data, Error>>(.failure(URLError(.timedOut)))
    URLSession.shared.dataTask(with: rq) { d, resp, e in
        if let e = e { result.value = .failure(e) }
        else if let h = resp as? HTTPURLResponse, !(200..<300).contains(h.statusCode) {
            result.value = .failure(NSError(domain: "HTTP", code: h.statusCode,
                                            userInfo: [NSLocalizedDescriptionKey: "HTTP \(h.statusCode)"]))
        } else { result.value = .success(d ?? Data()) }
        sem.signal()
    }.resume()
    if sem.wait(timeout: .now() + seconds + 5) == .timedOut { return .failure(URLError(.timedOut)) }
    return result.value
}

public func releaseLatest() -> Result<Release, Error> {
    switch httpGet("https://api.github.com/repos/" + FaroVersion.repo + "/releases/latest") {
    case .failure(let e): return .failure(e)
    case .success(let d):
        guard let r = releaseParse(d) else {
            return .failure(NSError(domain: "Faro", code: 1, userInfo: [NSLocalizedDescriptionKey: "GitHub"]))
        }
        return .success(r)
    }
}

// ------------------------------------------------------------------ signatures

/// ECDSA P-256 with SHA-256; the signature is base64 of r||s (64 bytes), the key base64 of X||Y.
func signatureValid(_ data: Data, _ sigBase64: String, _ keyBase64: String) -> Bool {
    #if canImport(CryptoKit)
    let clean = sigBase64.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let sig = Data(base64Encoded: clean), sig.count == 64,
          let key = Data(base64Encoded: keyBase64), key.count == 64,
          let pk = try? P256.Signing.PublicKey(rawRepresentation: key),
          let s = try? P256.Signing.ECDSASignature(rawRepresentation: sig) else { return false }
    return pk.isValidSignature(s, for: data)
    #else
    return false                        // only the Mac build checks signatures
    #endif
}

/// Signed by either of the author's keys.
public func releaseSigned(_ data: Data, _ sigBase64: String?) -> Bool {
    guard let sig = sigBase64 else { return false }
    return releaseKeys.contains { signatureValid(data, sig, $0) }
}

/// Whether this build can check signatures at all (the self-test skips those checks elsewhere).
public var signaturesAvailable: Bool {
    #if canImport(CryptoKit)
    return true
    #else
    return false
    #endif
}
