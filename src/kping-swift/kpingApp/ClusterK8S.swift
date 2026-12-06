//
//  ClusterK8S.swift
//  kping-gui
//
//  Created by Alejandro Garcia on 18/2/24.
//
//  Copyright © 2023-2026 Alejandro Garcia <iacobus75@gmail.com>  <alejandro@kayros.uno>
//
//  Licensed under the Apache License, Version 2.0 (the "License");
//  you may not use this file except in compliance with the License.
//  You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
//  See the License for the specific language governing permissions and
//  limitations under the License.

import Foundation
import Network
import SwiftData
import SwiftUI

///
/// Clase ClusterK8
///
@Observable
final class ClusterK8S: @unchecked Sendable, Identifiable, Hashable {

    static func == (lhs: ClusterK8S, rhs: ClusterK8S) -> Bool {
        return lhs.id == rhs.id
    }
    /// id de identificar único.
    let id: UUID
    
    ///Invalid id (cluster not initialice)
    static let idINVALID: UUID = UUID(uuidString: "00000000-0000-0000-0000-000000000000")!
    
    /// Data ClusterK8SData
    let clusterData: ClusterK8SData
    /// String output
    var kpingDataString:[RTTData] = [
       // RTTData(string: "", /*id: 0,*/ timeReceived: uptime(), delay: 0.0, rtt: 0.0)
    ]
    /// qpingData, array de RTTData para chart
    var kpingDataChart:[RTTData] = [
       // RTTData(string: "", /*id: 0, */timeReceived: uptime(), delay: 0.0, rtt: 0.0)
    ]
    /// Tiempo inicial
    //var startTime = uptime()
    /// Protocolo a utilizar en la conexion
    var kpingProtocol: String = "UDP+QUIC"
    ///Cluster state, refer to statoe
    var estadoCluster = "Stop"
    //Send interval between pings in ns
    var sendIntervalns = 1000 * 1000 * 1000//ns, default 1000ms=1seg
    /// Delay between send request
    //var delayns = 0.0  //ms
    //Para visualizar, datos en clusterk8s, el view debe de estar asociado a un objeto observble.
    /// Min RTT del cluster
    var minRTTns = 0.0
    ///medRTT
    var medRTTns = 0.0
    /// Max RTT del cluster
    var maxRTTns = 0.0
    /// Last RTT del cluster
    var actualRTTns = 0.0
    ///Counter
    private(set) var idCounter: Int64 = 0
    /// Número total de muestras recibidas (para la media aunque se recorte el chart)
    private(set) var totalSamples: Int64 = 0
    /// Número total de mensajes/paquetes enviados.
    private(set) var totalSent: Int64 = 0
    /// Número total de mensajes/paquetes perdidos (timeout sin respuesta).
    private(set) var totalLost: Int64 = 0
    /// Porcentaje de pérdida calculado sobre los enviados.
    var packetLossPercent: Double {
        guard totalSent > 0 else { return 0 }
        return Double(totalLost) / Double(totalSent) * 100.0
    }
    /// QCLient
    var qclient: QClient?
    
    /// init ClusterK8S
    init(clusterData: ClusterK8SData)  //Utilizar el mismo id del cluster que el modelo de datos ClusterK8SData
    {
        self.clusterData = clusterData
        self.id = clusterData.id
       // self.appData = appData
    }

    /// init ClusterK8S a partir de un host/puerto editables.
    /// Se crea un ClusterK8SData en memoria (no se inserta en SwiftData).
    init(host: String, port: UInt16)
    {
        let data = ClusterK8SData(
            id: UUID(),
            name: host,
            port: port,
            nodes: [host]
        )
        self.clusterData = data
        self.id = data.id
    }

    //dummy initialzer
    init()
    {
        self.clusterData = ClusterK8SData(id: ClusterK8S.idINVALID, name: "dummy", port: 0, nodes: [])
        self.id = UUID(uuidString: "00000000-0000-0000-0000-000000000000")!
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

//    func setClusterData(clusterData: ClusterK8SData) {
//        self.clusterData = clusterData
//        self.id = clusterData.id
//    }
    
    /// Resetear contadores y estadísticas
    func resetCounter() {
        kpingDataChart.removeAll(keepingCapacity: true)
        kpingDataString.removeAll(keepingCapacity: true)
        minRTTns = 0.0
        medRTTns = 0.0
        maxRTTns = 0.0
        actualRTTns = 0.0
        idCounter = 0
        totalSamples = 0
        totalSent = 0
        totalLost = 0
    }

    /// Registra una muestra de RTT: actualiza estadísticas, gráfica y registro.
    func recordSample(
        rtt: Double,
        delay: Double,
        timeReceived: Double,
        message: String
    ) {
        apply(
            samples: [
                ClientSample(
                    id: 0,
                    rttMicros: rtt,
                    delayMicros: delay,
                    timestampMicros: timeReceived,
                    message: message
                )
            ]
        )
    }

    /// Aplica un lote de muestras con una sola escritura de estadísticas.
    func apply(samples: [ClientSample]) {
        guard !samples.isEmpty else { return }

        var newMin = minRTTns
        var newMax = maxRTTns
        var newMed = medRTTns
        var newActual = actualRTTns
        var count = totalSamples

        for sample in samples {
            let rtt = sample.rttMicros
            count += 1
            newActual = rtt

            if rtt > newMax { newMax = rtt }
            if rtt < newMin || newMin == 0 { newMin = rtt }

            newMed = newMed == 0
                ? rtt
                : ((newMed * Double(count - 1)) + rtt) / Double(count)

            kpingDataChart.append(
                RTTData(
                    string: "",
                    timeReceived: sample.timestampMicros,
                    delay: sample.delayMicros,
                    rtt: rtt
                )
            )
            kpingDataString.append(
                RTTData(
                    string: sample.message,
                    timeReceived: sample.timestampMicros,
                    delay: sample.delayMicros,
                    rtt: rtt
                )
            )
        }

        totalSamples = count
        minRTTns = newMin
        maxRTTns = newMax
        medRTTns = newMed
        actualRTTns = newActual

        trimClientData()
    }

    /// Limita el historial del cliente al máximo de líneas de la GUI.
    private func trimClientData() {
        let maximum = KPingState.MAX_LINES_GUI
        if kpingDataChart.count > maximum {
            kpingDataChart.removeFirst(kpingDataChart.count - maximum)
        }
        if kpingDataString.count > maximum {
            kpingDataString.removeFirst(kpingDataString.count - maximum)
        }
    }
    
    func getCounterAndInc() -> Int64 {
        let counter = idCounter
        idCounter = idCounter + 1
        
        return counter
    }

    /// Registra un mensaje/paquete enviado.
    func incrementSent() {
        totalSent += 1
    }

    /// Registra un mensaje/paquete perdido (timeout sin respuesta).
    func incrementLost() {
        totalLost += 1
    }
}
