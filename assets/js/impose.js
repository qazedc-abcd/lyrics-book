/**
 * Lyrics Book - Vector PDF Imposition Bridge (pdf-lib)
 * Compatible with QuickJS (Windows/Linux/Android via flutter_js) & JavaScriptCore (iOS).
 * Requires globalThis.PDFLib to be evaluated beforehand.
 */
(function (global) {
  'use strict';

  const MM_TO_PT = 72.0 / 25.4;
  const B64_CHARS = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
  const B64_LOOKUP = new Uint8Array(256);
  for (let i = 0; i < B64_CHARS.length; i++) {
    B64_LOOKUP[B64_CHARS.charCodeAt(i)] = i;
  }

  function base64ToUint8Array(base64) {
    const clean = base64.replace(/[\r\n\s]/g, '');
    const len = clean.length;
    let pad = 0;
    if (len >= 2 && clean[len - 1] === '=') pad++;
    if (len >= 2 && clean[len - 2] === '=') pad++;
    const out = new Uint8Array(((len * 3) >> 2) - pad);

    let p = 0;
    for (let i = 0; i < len; i += 4) {
      const a = B64_LOOKUP[clean.charCodeAt(i)];
      const b = B64_LOOKUP[clean.charCodeAt(i + 1)];
      const c = B64_LOOKUP[clean.charCodeAt(i + 2)];
      const d = B64_LOOKUP[clean.charCodeAt(i + 3)];
      const triple = (a << 18) | (b << 12) | (c << 6) | d;
      if (p < out.length) out[p++] = (triple >> 16) & 0xff;
      if (p < out.length) out[p++] = (triple >> 8) & 0xff;
      if (p < out.length) out[p++] = triple & 0xff;
    }
    return out;
  }

  function uint8ArrayToBase64(bytes) {
    const chunks = [];
    const len = bytes.length;
    for (let i = 0; i < len; i += 3) {
      const b0 = bytes[i];
      const b1 = i + 1 < len ? bytes[i + 1] : 0;
      const b2 = i + 2 < len ? bytes[i + 2] : 0;
      const triple = (b0 << 16) | (b1 << 8) | b2;
      chunks.push(
        B64_CHARS[(triple >> 18) & 63],
        B64_CHARS[(triple >> 12) & 63],
        i + 1 < len ? B64_CHARS[(triple >> 6) & 63] : '=',
        i + 2 < len ? B64_CHARS[triple & 63] : '='
      );
    }
    return chunks.join('');
  }

  function drawGuideMarks(page, sheetW, sheetH, marks, rgb) {
    if (!marks) return;
    const markColor = rgb(0.5, 0.5, 0.5);
    const midX = sheetW / 2;

    // 骑马钉/分帖中缝折痕短刻度（顶部与底部各 4mm，不侵入文字区）
    if (marks.centerFoldTick) {
      const tick = 4.0 * MM_TO_PT;
      page.drawLine({ start: { x: midX, y: 0 }, end: { x: midX, y: tick }, thickness: 0.4, color: markColor });
      page.drawLine({ start: { x: midX, y: sheetH - tick }, end: { x: midX, y: sheetH }, thickness: 0.4, color: markColor });
    }

    // 中裁叠放中缝虚线裁切线
    if (marks.centerCutLine) {
      page.drawLine({
        start: { x: midX, y: 0 },
        end: { x: midX, y: sheetH },
        thickness: 0.35,
        color: markColor,
        dashArray: [3, 3],
      });
    }

    // 厂印四角裁切角线（配合 bleedMm 使用）
    if (marks.cornerCropMarks && marks.bleedMm > 0) {
      const b = marks.bleedMm * MM_TO_PT;
      const gap = 1.0 * MM_TO_PT;
      const drawCorner = (cx, cy, dx, dy) => {
        page.drawLine({
          start: { x: cx + dx * gap, y: cy },
          end: { x: cx + dx * b, y: cy },
          thickness: 0.4,
          color: markColor,
        });
        page.drawLine({
          start: { x: cx, y: cy + dy * gap },
          end: { x: cx, y: cy + dy * b },
          thickness: 0.4,
          color: markColor,
        });
      };
      drawCorner(b, b, -1, -1);
      drawCorner(sheetW - b, b, 1, -1);
      drawCorner(b, sheetH - b, -1, 1);
      drawCorner(sheetW - b, sheetH - b, 1, 1);
    }
  }

  /**
   * 核心入口：由 Dart 通过 flutter_js 调用
   * @param {string} srcPdfBase64 阶段一生成的逻辑单页 PDF (Base64)
   * @param {string} planJson     ImpositionPlan 序列化 JSON
   * @returns {Promise<string>}   拼版后的矢量 PDF (Base64)
   */
  async function imposePdfBase64(srcPdfBase64, planJson) {
    if (!global.PDFLib) {
      throw new Error('PDFLib is not loaded. Evaluate pdf-lib.min.js first.');
    }
    const { PDFDocument, degrees, rgb } = global.PDFLib;
    const plan = typeof planJson === 'string' ? JSON.parse(planJson) : planJson;

    const srcBytes = base64ToUint8Array(srcPdfBase64);
    const srcDoc = await PDFDocument.load(srcBytes);
    const outDoc = await PDFDocument.create();

    // 将源 PDF 所有页一次性嵌入为 PDF Form XObject（纯矢量、零重复流）
    const embeddedPages = await outDoc.embedPages(srcDoc.getPages());
    const totalSrcPages = embeddedPages.length;

    const sheetW = plan.sheetWidthMm * MM_TO_PT;
    const sheetH = plan.sheetHeightMm * MM_TO_PT;

    for (const sheet of plan.sheets) {
      const outPage = outDoc.addPage([sheetW, sheetH]);
      const flipSheet180 = Boolean(sheet.rotate180);

      for (const slot of sheet.slots) {
        const idx = slot.pageNumber ? slot.pageNumber - 1 : -1;
        if (idx < 0 || idx >= totalSrcPages) continue; // 空白补页直接跳过

        const embedded = embeddedPages[idx];
        const slotW = slot.widthMm * MM_TO_PT;
        const slotH = slot.heightMm * MM_TO_PT;

        // 等比适配槽位：源页为 A4 自动按 0.7071 缩进 A5 槽位；源页为 A5 则 1:1 居中贴合
        const scale = Math.min(slotW / embedded.width, slotH / embedded.height);
        const drawW = embedded.width * scale;
        const drawH = embedded.height * scale;

        // 未旋转状态下的左下角坐标（含居中对齐与爬移偏移）
        let bx = slot.xMm * MM_TO_PT + (slotW - drawW) / 2 + (slot.offsetXMm || 0) * MM_TO_PT;
        let by = slot.yMm * MM_TO_PT + (slotH - drawH) / 2 + (slot.offsetYMm || 0) * MM_TO_PT;
        let rot = ((slot.rotation || 0) % 360 + 360) % 360;

        // 长边翻转：整张纸绕中心点精确旋转 180°（左右互换 + 内容倒置，兼容所有打印机驱动）
        if (flipSheet180) {
          bx = sheetW - bx - drawW;
          by = sheetH - by - drawH;
          rot = (rot + 180) % 360;
        }

        // pdf-lib 绕 (x, y) 锚点旋转，180° 需将锚点移至盒体右上角
        let anchorX = bx;
        let anchorY = by;
        if (rot === 180) {
          anchorX = bx + drawW;
          anchorY = by + drawH;
        }

        outPage.drawPage(embedded, {
          x: anchorX,
          y: anchorY,
          xScale: scale,
          yScale: scale,
          rotate: degrees(rot),
        });
      }

      drawGuideMarks(outPage, sheetW, sheetH, plan.marks, rgb);
    }

    const outBytes = await outDoc.save();
    return uint8ArrayToBase64(outBytes);
  }

  global.imposePdfBase64 = imposePdfBase64;
})(globalThis);

