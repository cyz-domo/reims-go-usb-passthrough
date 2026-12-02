// SPDX-License-Identifier: Apache-2.0
ObjC.import("AppKit");

function run(args) {
    const [source, destination] = args;
    const avatar = $.NSImage.alloc.initWithContentsOfFile(source);
    if (!avatar.isValid) throw Error("Could not open the avatar image");

    const edge = 512;
    const margin = 45;
    const body = edge - margin * 2;
    const iconBounds = $.NSMakeRect(0, 0, edge, edge);
    const avatarBounds = $.NSMakeRect(margin, margin, body, body);
    const corner = body * 0.225;
    const mask = $.NSBezierPath.bezierPathWithRoundedRectXRadiusYRadius(
        avatarBounds, corner, corner
    );
    const { width, height } = avatar.size;
    const cropEdge = Math.min(width, height);
    const crop = $.NSMakeRect((width - cropEdge) / 2, (height - cropEdge) / 2, cropEdge, cropEdge);
    const icon = $.NSImage.alloc.initWithSize($.NSMakeSize(edge, edge));

    icon.lockFocus;
    try {
        $.NSColor.clearColor.set;
        $.NSRectFillUsingOperation(iconBounds, $.NSCompositingOperationCopy);
        $.NSGraphicsContext.currentContext.setImageInterpolation($.NSImageInterpolationHigh);
        mask.addClip;
        $.NSColor.whiteColor.set;
        $.NSRectFill(avatarBounds);
        avatar.drawInRectFromRectOperationFraction(
            avatarBounds, crop, $.NSCompositingOperationSourceOver, 1
        );
    } finally {
        icon.unlockFocus;
    }

    const bitmap = $.NSBitmapImageRep.imageRepWithData(icon.TIFFRepresentation);
    const png = bitmap.representationUsingTypeProperties($.NSBitmapImageFileTypePNG, $({}));
    if (!png.writeToFileAtomically(destination, true)) throw Error("Could not write the app icon");
}
