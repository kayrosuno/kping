//
//  MtlViewCustom.swift
//  p4
//
//  Created by Alejandro Garcia on 25/2/23.
//
//  Copyright © 2023-2024 Alejandro Garcia <iacobus75@gmail.com>  <alejandro@kayros.uno>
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
import MetalKit


class MTKViewCustom: MTKView
{
//    var view: UIView
//    
//    init(view: UIView)
//    {
//        self.view = view
//        super.init(
//    }
    
    /// True mientras se esta arrastrando la esfera con un solo dedo.
    var isPanningWithOneFinger: Bool = false

    /// Distancia (en puntos) entre los dos primeros dedos en el ultimo frame del pellizco.
    /// 0 = no hay pellizco activo.
    var lastPinchDistance: CGFloat = 0.0
   
}


#if canImport(AppKit)
//--- Keyboard Input ---
extension MTKViewCustom { // <<<< -----------------Replace GameView with the view name you want keyboard input on
    override var acceptsFirstResponder: Bool { return true }
    
    
    override func keyDown(with event: NSEvent) {
        Keyboard.SetKeyPressed(event.keyCode, isOn: true)
       // print("Keydown")
        
        self.setNeedsDisplay(self.bounds)
    }
    
    override func keyUp(with event: NSEvent) {
        Keyboard.SetKeyPressed(event.keyCode, isOn: false)
       // print("Keyup")
        self.setNeedsDisplay(self.bounds)
    }
}



//--- Mouse Button Input ---
extension MTKViewCustom {  // <<<< -----------------Replace GameView with the view name you want keyboard input on
    override func mouseDown(with event: NSEvent) {
        Mouse.SetMouseButtonPressed(button: event.buttonNumber, isOn: true)
        Mouse.ResetMouseDelta()
        //self.setNeedsDisplay(self.bounds)
    }
    
    override func mouseUp(with event: NSEvent) {
        Mouse.SetMouseButtonPressed(button: event.buttonNumber, isOn: false)
    }
    
    override func rightMouseDown(with event: NSEvent) {
        Mouse.SetMouseButtonPressed(button: event.buttonNumber, isOn: true)
        Mouse.ResetMouseDelta()
    }
    
    override func rightMouseUp(with event: NSEvent) {
        Mouse.SetMouseButtonPressed(button: event.buttonNumber, isOn: false)
    }
    
    override func otherMouseDown(with event: NSEvent) {
        Mouse.SetMouseButtonPressed(button: event.buttonNumber, isOn: true)
        Mouse.ResetMouseDelta()
    }
    
    override func otherMouseUp(with event: NSEvent) {
        Mouse.SetMouseButtonPressed(button: event.buttonNumber, isOn: false)
    }
    
}

// --- Mouse Movement ---
extension MTKViewCustom {  // <<<< -----------------Replace GameView with the view name you want keyboard input on
    override func mouseMoved(with event: NSEvent) {
        setMousePositionChanged(event: event)
    }
    
    override func scrollWheel(with event: NSEvent) {
        Mouse.ScrollMouse(deltaY: Float(event.deltaY))
        self.setNeedsDisplay(self.bounds)
    }
    
    override func mouseDragged(with event: NSEvent) {
        setMousePositionChanged(event: event)
       
    }
    
    override func rightMouseDragged(with event: NSEvent) {
        setMousePositionChanged(event: event)
    }
    
    override func otherMouseDragged(with event: NSEvent) {
        setMousePositionChanged(event: event)
        
    }
    
    private func setMousePositionChanged(event: NSEvent){
        let overallLocation = SIMD2(Float(event.locationInWindow.x),
                                     Float(event.locationInWindow.y))
        let deltaChange = SIMD2(Float(event.deltaX),
                                 Float(event.deltaY))
        Mouse.SetMousePositionChange(overallPosition: overallLocation,
                                     deltaPosition: deltaChange)
        
        //print("Mouse overall:\(overallLocation)")
        //print("Mouse overall:\(deltaChange)")
        self.setNeedsDisplay(self.bounds)
    }
    
    override func updateTrackingAreas() {
        let area = NSTrackingArea(rect: self.bounds,
                                  options: [NSTrackingArea.Options.activeAlways,
                                            NSTrackingArea.Options.mouseMoved,
                                            NSTrackingArea.Options.enabledDuringMouseDrag],
                                  owner: self,
                                  userInfo: nil)
        self.addTrackingArea(area)
    }
    
}
#endif




#if canImport(UIKit)
//--- Touch Input (iOS/iPadOS) ---
// Un dedo: arrastrar/mover la esfera (rotar la camara).
// Dos dedos: pellizco -> zoom de la esfera (fov del renderer).
extension MTKViewCustom {

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        let active = activeTouches(event: event, fallback: touches)
        clearNavigationInput()

        if active.count >= 2 {
            // Dos o mas dedos: pellizco (zoom). No se mueve la esfera.
            isPanningWithOneFinger = false
            lastPinchDistance = distanceBetween(active)
        } else if active.count == 1 {
            // Un dedo: mover/rotar la esfera (equivale a pulsar boton izquierdo y arrastrar).
            isPanningWithOneFinger = true
            lastPinchDistance = 0
            Mouse.SetMouseButtonPressed(button: MouseCodes.left.rawValue, isOn: true)
            Mouse.ResetMouseDelta()
        }
    }

    override func touchesMoved(
        _ touches: Set<UITouch>,
        with event: UIEvent?
    ) {
        let active = activeTouches(event: event, fallback: touches)

        if active.count >= 2 {
            // Dos dedos: pellizco -> zoom (fov). Separar dedos acerca, juntar aleja.
            // Se reutiliza la rueda del raton: RendererMesh1 consume el scroll en check_mouse().
            isPanningWithOneFinger = false
            Mouse.SetMouseButtonPressed(button: MouseCodes.left.rawValue, isOn: false)
            Mouse.ResetMouseDelta()

            let currentDistance = distanceBetween(active)
            if lastPinchDistance > 0 {
                let delta = currentDistance - lastPinchDistance
                Mouse.ScrollMouse(deltaY: Float(delta) * pinchSensitivity)
            }
            lastPinchDistance = currentDistance
            return
        }

        guard isPanningWithOneFinger,
              let touch = active.first else {
            // Gesto cancelado o sin dedos validos: no ampliar ni reducir, no mover.
            isPanningWithOneFinger = false
            lastPinchDistance = 0
            clearNavigationInput()
            return
        }

        let current = touch.location(in: self)
        let previous = touch.previousLocation(in: self)

        // Se reutiliza la navegacion de raton: el renderer solo aplica yaw/pitch cuando el
        // boton izquierdo esta pulsado y consume los deltas acumulados.
        // En UIKit la Y crece hacia abajo, igual que los deltas de raton en AppKit.
        let delta = SIMD2<Float>(Float(current.x - previous.x),
                                 Float(current.y - previous.y))
        Mouse.SetMousePositionChange(overallPosition: SIMD2<Float>(Float(current.x),
                                                                  Float(current.y)),
                                     deltaPosition: delta)
    }

    override func touchesEnded(
        _ touches: Set<UITouch>,
        with event: UIEvent?
    ) {
        // Dedos que siguen en pantalla (los de 'touches' acaban de levantarse).
        let remaining = activeTouches(event: event, fallback: touches)
            .filter { $0.phase != .ended && $0.phase != .cancelled }

        if remaining.count < 2 {
            // Ya no hay pellizco posible.
            lastPinchDistance = 0
        }

        if remaining.isEmpty {
            // Sin dedos: estado a reposo.
            isPanningWithOneFinger = false
            clearNavigationInput()
        } else if isPanningWithOneFinger {
            // Se levanto un dedo y queda el que estaba arrastrando: seguir rotando sin salto
            // (la posicion anterior de ese dedo se toma en el siguiente touchesMoved).
            Mouse.ResetMouseDelta()
        } else {
            // Se levanto un dedo de un pellizco y queda otro: no se reactiva el arrastre
            // para evitar un salto brusco de la esfera. El usuario vuelve a tocar para mover.
            isPanningWithOneFinger = false
            clearNavigationInput()
        }
    }

    override func touchesCancelled(
        _ touches: Set<UITouch>,
        with event: UIEvent?
    ) {
        isPanningWithOneFinger = false
        lastPinchDistance = 0
        clearNavigationInput()
    }

    /// Sensibilidad del pellizco aplicada al zoom (fov). El fov se mueve en grados
    /// (clamp 1...80 en RendererMesh1), asi que un factor pequeno da un zoom suave.
    private var pinchSensitivity: Float { 0.1 }

    /// Deja el estado de navegacion de raton/teclado en reposo.
    private func clearNavigationInput() {
        Mouse.SetMouseButtonPressed(button: 0, isOn: false)
        Mouse.ResetMouseDelta()
        Keyboard.SetKeyPressed(KeyCodes.w.rawValue, isOn: false)
        Keyboard.SetKeyPressed(KeyCodes.s.rawValue, isOn: false)
    }

    /// Distancia en puntos entre los dos primeros toques (los dedos del pellizco).
    private func distanceBetween(_ touches: [UITouch]) -> CGFloat {
        guard touches.count >= 2 else { return 0 }
        let p0 = touches[0].location(in: self)
        let p1 = touches[1].location(in: self)
        let dx = p1.x - p0.x
        let dy = p1.y - p0.y
        return sqrt(dx * dx + dy * dy)
    }

    /// Toques activos sobre esta vista (todos los dedos en pantalla, filtrados a self).
    private func activeTouches(event: UIEvent?, fallback: Set<UITouch>) -> [UITouch] {
        if let all = event?.allTouches {
            return all.filter { $0.view === self }
        }
        return Array(fallback)
    }
}
#endif

