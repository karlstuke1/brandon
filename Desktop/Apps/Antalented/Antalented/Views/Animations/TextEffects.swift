import SwiftUI

/// iOS 18 TextRenderer for per-glyph animation
/// If deployment target is < iOS 18, graceful degradation to opacity modifier is required.
@available(iOS 18.0, *)
struct CinematicTextRenderer: TextRenderer, Animatable {
    var progress: Double
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }
    
    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        let allLines = layout.flatMap { $0 }
        let allRuns = allLines.flatMap { $0 }
        
        let totalGlyphs = allRuns.reduce(0) { $0 + $1.count }
        var currentGlyph = 0
        
        for run in allRuns {
            for glyph in run {
                // Determine reveal based on progression
                let normalizedIndex = Double(currentGlyph) / Double(max(1, totalGlyphs - 1))
                
                // Staggered reveal
                let glyphProgress = max(0.0, min(1.0, (progress - normalizedIndex * 0.5) * 2.0))
                
                var copyContext = context
                
                // Add blur/offset based on progress
                let blur = (1.0 - glyphProgress) * 5.0
                let yOffset = (1.0 - glyphProgress) * 10.0
                
                copyContext.addFilter(.blur(radius: blur))
                copyContext.translateBy(x: 0, y: yOffset)
                copyContext.opacity = glyphProgress
                
                copyContext.draw(glyph, options: .disablesSubpixelQuantization)
                
                currentGlyph += 1
            }
        }
    }
}

struct KeywordEmphasisModifier: ViewModifier {
    let word: String
    let color: Color
    
    func body(content: Content) -> some View {
        // Basic implementation for iOS < 18 or simple cases
        content
    }
}
