//
//  JSONEncoderFactory.swift
//  jue
//
//  备份 JSON 编解码工厂(详细开发文档 §12.1)。
//  export_time 使用 ISO8601;业务时间戳在 Record 中已是 INTEGER 毫秒,不受影响。
//

import Foundation

enum JSONEncoderFactory {

    static func makeBackupEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    static func makeBackupDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
