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
    
    var deltaX = 0.0
    var deltaY = 0.0
    var lastX = 0.0
    var lastY = 0.0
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
//--- Keyboard Input ---
extension MTKViewCustom { // <<<< -----------------Replace GameView with the view name you want keyboard input on
    
    
    
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        let active = activeTouches(event: event, fallback: touches)
        if active.count >= 2 {
            // Dos dedos: pellizco (zoom). No rotar ni mover la camara.
            lastPinchDistance = distanceBetween(active)
            Mouse.SetMouseButtonPressed(button: 0, isOn: false)
            Mouse.ResetMouseDelta()
            deltaX = 0.0
            deltaY = 0.0
        } else if let touch = touches.first {
            // Un dedo: rotar la camara (comportamiento existente).
            let position = touch.location(in: self)
            lastX = position.x
            lastY = position.y
            Mouse.SetMouseButtonPressed(button: 0, isOn: true)
            Mouse.ResetMouseDelta()
            deltaX = 0.0
            deltaY = 0.0
            Keyboard.SetKeyPressed(KeyCodes.w.rawValue, isOn: true)
        }
    }

    override func touchesMoved(
        _ touches: Set<UITouch>,
        with event: UIEvent?
    ) {
        let active = activeTouches(event: event, fallback: touches)
        if active.count >= 2 {
            // Dos dedos: pellizco -> zoom (fov). Separar dedos acerca, juntar aleja.
            let currentDistance = distanceBetween(active)
            if lastPinchDistance > 0 {
                let delta = currentDistance - lastPinchDistance
                Mouse.ScrollMouse(deltaY: Float(delta) * pinchSensitivity)
            }
            lastPinchDistance = currentDistance
            return
        }

        // Un dedo: rotar la camara.
        if let touch = touches.first {
            let position = touch.location(in: self)
            setMousePositionChanged(location: position)
            deltaX = position.x - lastX
            deltaY = position.y - lastY
            lastX = position.x
            lastY = position.y
        }
    }

    override func touchesEnded(
        _ touches: Set<UITouch>,
        with event: UIEvent?
    ) {
        let remaining = activeTouches(event: event, fallback: touches)
            .filter { $0.phase != .ended && $0.phase != .cancelled }
        if remaining.count < 2 {
            lastPinchDistance = 0
        }
        if remaining.isEmpty {
            Mouse.SetMouseButtonPressed(button: 0, isOn: false)
            Keyboard.SetKeyPressed(KeyCodes.w.rawValue, isOn: false)
            Keyboard.SetKeyPressed(KeyCodes.s.rawValue, isOn: false)
        } else if let touch = remaining.first {
            // Queda un dedo: reanudar rotacion sin salto.
            let position = touch.location(in: self)
            lastX = position.x
            lastY = position.y
            Mouse.ResetMouseDelta()
        }
    }

    override func touchesCancelled(
        _ touches: Set<UITouch>,
        with event: UIEvent?
    ) {
        lastPinchDistance = 0
        Mouse.SetMouseButtonPressed(button: 0, isOn: false)
        Keyboard.SetKeyPressed(KeyCodes.w.rawValue, isOn: false)
        Keyboard.SetKeyPressed(KeyCodes.s.rawValue, isOn: false)
    }

    /// Sensibilidad del pellizco aplicada al zoom (fov).
    private var pinchSensitivity: Float { 0.1 }

    /// Toques activos sobre esta vista (todos los dedos en pantalla, filtrados a self).
    private func activeTouches(event: UIEvent?, fallback: Set<UITouch>) -> [UITouch] {
        if let all = event?.allTouches {
            return all.filter { $0.view === self }
        }
        return Array(fallback)
    }

    /// Distancia en puntos entre los dos primeros toques.
    private func distanceBetween(_ touches: [UITouch]) -> CGFloat {
        guard touches.count >= 2 else { return 0 }
        let p0 = touches[0].location(in: self)
        let p1 = touches[1].location(in: self)
        let dx = p1.x - p0.x
        let dy = p1.y - p0.y
        return sqrt(dx * dx + dy * dy)
    }

    private func setMousePositionChanged(location: CGPoint){
        let overallLocation = SIMD2(Float(location.x),
                                     Float(location.y))
        let deltaChange = SIMD2(Float(deltaX),
                                 Float(deltaY))
        Mouse.SetMousePositionChange(overallPosition: overallLocation,
                                     deltaPosition: deltaChange)
        
        //print("Mouse overall:\(overallLocation)")
        //print("Mouse delta:\(deltaChange)")
    }
    
}
#endif
