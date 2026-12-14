// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

package android.print;

import android.content.Context;
import android.os.CancellationSignal;
import android.os.ParcelFileDescriptor;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.IOException;

/**
 * Lyrics Book 最小的静默打印辅助类：
 * 直接驱动 WebView 的 {@link PrintDocumentAdapter}，把打印内容写进缓存目录里的 PDF 文件
 * 再读回字节，不弹出系统打印对话框。
 *
 * 说明：PrintDocumentAdapter 的 LayoutResultCallback / WriteResultCallback 构造器是包内可见的，
 * 所以本类放在 {@code android.print} 包内以复用系统回调类型（仅使用公开的 onLayout/onWrite 契约）。
 */
public final class SilentPdfPrinter {
    public interface Callback {
        void onSuccess(byte[] pdf);

        void onError(String message);
    }

    private SilentPdfPrinter() {
    }

    public static void print(
            final Context context,
            final PrintDocumentAdapter adapter,
            final PrintAttributes attributes,
            final Callback callback) {
        try {
            adapter.onLayout(
                    null,
                    attributes,
                    null,
                    new PrintDocumentAdapter.LayoutResultCallback() {
                        @Override
                        public void onLayoutFinished(PrintDocumentInfo info, boolean changed) {
                            writeToFile(context, adapter, callback);
                        }

                        @Override
                        public void onLayoutFailed(CharSequence error) {
                            callback.onError("打印页面布局失败: " + error);
                        }

                        @Override
                        public void onLayoutCancelled() {
                            callback.onError("打印页面布局被取消");
                        }
                    },
                    null);
        } catch (Throwable error) {
            callback.onError("启动静默打印失败: " + error.getMessage());
        }
    }

    private static void writeToFile(
            final Context context,
            final PrintDocumentAdapter adapter,
            final Callback callback) {
        final File outputFile;
        try {
            outputFile = File.createTempFile("lyrics_book_", ".pdf", context.getCacheDir());
        } catch (IOException error) {
            callback.onError("创建临时 PDF 失败: " + error.getMessage());
            return;
        }

        final Runnable cleanup = () -> {
            //noinspection ResultOfMethodCallIgnored
            outputFile.delete();
            adapter.onFinish();
        };

        try {
            adapter.onWrite(
                    new PageRange[] {PageRange.ALL_PAGES},
                    ParcelFileDescriptor.open(
                            outputFile,
                            ParcelFileDescriptor.MODE_READ_WRITE
                                    | ParcelFileDescriptor.MODE_TRUNCATE),
                    new CancellationSignal(),
                    new PrintDocumentAdapter.WriteResultCallback() {
                        @Override
                        public void onWriteFinished(PageRange[] pages) {
                            try {
                                byte[] bytes = readAll(outputFile);
                                if (bytes.length == 0) {
                                    callback.onError("打印结果为空");
                                } else {
                                    callback.onSuccess(bytes);
                                }
                            } catch (IOException error) {
                                callback.onError("读取 PDF 失败: " + error.getMessage());
                            } finally {
                                cleanup.run();
                            }
                        }

                        @Override
                        public void onWriteFailed(CharSequence error) {
                            try {
                                callback.onError("写入 PDF 失败: " + error);
                            } finally {
                                cleanup.run();
                            }
                        }

                        @Override
                        public void onWriteCancelled() {
                            try {
                                callback.onError("写入 PDF 被取消");
                            } finally {
                                cleanup.run();
                            }
                        }
                    });
        } catch (Throwable error) {
            cleanup.run();
            callback.onError("写入 PDF 失败: " + error.getMessage());
        }
    }

    private static byte[] readAll(File file) throws IOException {
        try (FileInputStream input = new FileInputStream(file);
             ByteArrayOutputStream output = new ByteArrayOutputStream()) {
            byte[] buffer = new byte[8192];
            int count;
            while ((count = input.read(buffer)) != -1) {
                output.write(buffer, 0, count);
            }
            return output.toByteArray();
        }
    }
}
