//
//  DatabaseManager.swift
//  jue
//
//  数据库管理器(详细开发文档 §3.1、§4.2、§9.1)。
//  全局唯一数据库入口:所有 Repository/Service 共享同一 DatabasePool,
//  页面不得自行创建 DatabaseManager。
//

import Foundation
import GRDB

final class DatabaseManager: Sendable {

    let dbPool: DatabasePool

    init(databaseURL: URL) throws {
        // 确保数据库目录存在(Application Support/JUE/)
        let directory = databaseURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        var configuration = Configuration()
        // 启用外键检查(开发文档 §3.1)
        configuration.foreignKeysEnabled = true
        configuration.busyMode = .timeout(5)
        configuration.prepareDatabase { db in
            // WAL:提高读写并发能力
            try db.execute(sql: "PRAGMA journal_mode = WAL")
            // 本地应用的性能与持久性平衡
            try db.execute(sql: "PRAGMA synchronous = NORMAL")
            try db.execute(sql: "PRAGMA temp_store = MEMORY")
        }

        dbPool = try DatabasePool(path: databaseURL.path, configuration: configuration)

        // 文件保护等级(开发文档 §16.2):
        // 设备首次解锁后系统可在适当的后台状态下访问数据库文件。
        // 设置失败不阻塞启动(保护等级为纵深防御,非功能前提)。
        try? FileManager.default.setAttributes(
            [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
            ofItemAtPath: databaseURL.path
        )

        // 执行迁移(失败将终止启动流程,由调用方提示恢复,开发文档 §4.1)
        try DatabaseMigrations.migrate(dbPool)

        // WAL/-wal/-shm 与主库同等保护(优化文档 6.1:不能只设置主库文件)
        for suffix in ["-wal", "-shm"] {
            let sidecar = URL(fileURLWithPath: databaseURL.path + suffix)
            if FileManager.default.fileExists(atPath: sidecar.path) {
                try? FileManager.default.setAttributes(
                    [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                    ofItemAtPath: sidecar.path
                )
            }
        }
    }

    /// 正式数据库路径:Application Support/JUE/jue.sqlite
    static func defaultURL() throws -> URL {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            throw JUEError.databaseError(underlying: "Application Support directory unavailable")
        }
        return base.appendingPathComponent("JUE/jue.sqlite")
    }

    /// 测试用临时数据库(开发文档 §14.3:每个测试使用独立数据库文件)
    static func makeTemporary() throws -> DatabaseManager {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("jue-testing-\(UUID().uuidString).sqlite")
        return try DatabaseManager(databaseURL: url)
    }
}
