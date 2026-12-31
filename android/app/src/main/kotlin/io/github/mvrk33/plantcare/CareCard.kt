package io.github.mvrk33.plantcare

import android.app.PendingIntent
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.os.Build
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject

/**
 * The coloured card inside a reminder: the garden of the Today page with the
 * plant that writes, and small faces of the others.
 *
 * Up to Android 11 the card is the whole notification. From 12 on, Android puts
 * it into a frame of its own, with its own buttons. Other colours for that frame
 * are only for calls, media and apps that keep running.
 */
class CareCard(json: JSONObject) {
    private class Face(json: JSONObject) {
        val photo: String? = json.word("photo")
        val picture: String? = json.word("picture")?.takeIf { it.matches(Regex("[a-z_]+")) }
    }

    private val line: String? = json.word("line")
    private val more: String = json.word("more").orEmpty()
    private val speaker = Face(json)
    private val others = json.optJSONArray("others")
        ?.let { list -> (0 until minOf(list.length(), MOST)).map { Face(list.getJSONObject(it)) } }
        .orEmpty()

    /** Plain reminders have none. */
    val isDrawn get() = line != null

    fun folded(context: Context, title: String) =
        RemoteViews(context.packageName, R.layout.care_folded).apply {
            // There is no room for much larger words.
            val scale = scaleOf(context, if (isFramed) 1.1f else 1.3f)
            setImageViewBitmap(R.id.care_ground, ground(context, if (isFramed) 48 else 64, isLow = true))
            setPicture(R.id.care_face, round(context, speaker, 46f))
            setWords(R.id.care_title, title, 14.5f * scale)
            setWords(R.id.care_line, line.orEmpty(), 12.5f * scale)
            setContentDescription(R.id.care_card, "$title. $line")
        }

    fun opened(context: Context, title: String, text: String, press: PendingIntent?, later: String) =
        RemoteViews(context.packageName, R.layout.care_opened).apply {
            val scale = scaleOf(context, 1.3f)
            setImageViewBitmap(R.id.care_ground, ground(context, 136, isLow = false))
            // Large words need the room.
            setPicture(R.id.care_face, if (scale > 1.2f) null else standing(context))
            setWords(R.id.care_title, title, 18.5f * scale)
            setWords(R.id.care_line, line.orEmpty(), 14f * scale)
            setPicture(R.id.care_faces, row(context))
            setWords(R.id.care_more, more, 13f * scale)
            show(R.id.care_others, others.isNotEmpty())
            show(R.id.care_later, press != null)
            if (press != null) {
                setTextViewText(R.id.care_later, later)
                setOnClickPendingIntent(R.id.care_later, press)
            }
            setContentDescription(R.id.care_card, "$title. $text")
        }

    // The pictures. All are small: Android refuses what needs a lot of memory.

    /** As wide as the card, or the layout would stretch the sun. */
    private fun ground(context: Context, height: Int, isLow: Boolean): Bitmap {
        val scale = minOf(densityOf(context), 2f)
        val screen = context.resources.configuration.smallestScreenWidthDp.takeIf { it > 0 } ?: 360
        val width = (screen - if (isFramed) FRAME else 0).coerceIn(200, 480)
        val bitmap = Bitmap.createBitmap(
            (width * scale).toInt(), (height * scale).toInt(), Bitmap.Config.ARGB_8888,
        )
        val w = width.toFloat()
        val h = height.toFloat()
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        Canvas(bitmap).apply {
            scale(scale, scale)
            drawColor(SKY)
            paint.color = 0x17FFFFFF
            paint.style = Paint.Style.STROKE
            paint.strokeWidth = 1.2f
            var y = -60f
            while (y < h + 60) {
                drawPath(
                    Path().apply {
                        moveTo(-20f, y + 60)
                        cubicTo(80f, y + 10, 200f, y + 120, 400f, y + 30)
                    },
                    paint,
                )
                y += 10
            }
            paint.style = Paint.Style.FILL
            if (!isLow) {
                paint.color = 0x33FFD45E
                drawCircle(w - 26, 26f, 19f, paint)
                paint.color = 0xFFFFC93C.toInt()
                drawCircle(w - 26, 26f, 13f, paint)
            }
            paint.color = HILL
            val top = if (isLow) h * 0.72f else h * 0.70f
            drawPath(
                Path().apply {
                    moveTo(0f, top + 6)
                    cubicTo(w * 0.3f, top - 14, w * 0.65f, top - 6, w, top + 4)
                    lineTo(w, h)
                    lineTo(0f, h)
                    close()
                },
                paint,
            )
        }
        return bitmap
    }

    /** On the hill: a photo in a white frame, or the picture with its shadow. */
    private fun standing(context: Context): Bitmap? {
        val d = densityOf(context)
        val w = 108 * d
        val h = 120 * d
        val bitmap = Bitmap.createBitmap(w.toInt(), h.toInt(), Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        val photo = photoOf(speaker)
        if (photo != null) {
            val side = 92 * d
            canvas.rotate(3f, w / 2, h / 2)
            val place = RectF(w - side - 4 * d, h - side - 16 * d, w - 4 * d, h - 16 * d)
            paint.color = Color.WHITE
            paint.setShadowLayer(5 * d, 0f, 2 * d, 0x55000000)
            canvas.drawRoundRect(place, 16 * d, 16 * d, paint)
            paint.clearShadowLayer()
            place.inset(4 * d, 4 * d)
            canvas.clipPath(Path().apply { addRoundRect(place, 12 * d, 12 * d, Path.Direction.CW) })
            canvas.drawBitmap(photo, null, place, paint)
            return bitmap
        }
        val drawn = pictureOf(context, speaker) ?: return null
        val side = 98 * d
        paint.color = 0x33000000
        canvas.drawOval(RectF(w - side * 0.82f, h - 20 * d, w - side * 0.18f, h - 10 * d), paint)
        paint.color = Color.BLACK
        canvas.drawBitmap(drawn, null, RectF(w - side, h - side - 14 * d, w, h - 14 * d), paint)
        return bitmap
    }

    /** A round face with a white edge. */
    private fun round(context: Context, face: Face, dp: Float): Bitmap? {
        val side = dp * densityOf(context)
        val photo = photoOf(face)
        val drawn = photo ?: pictureOf(context, face) ?: return null
        val bitmap = Bitmap.createBitmap(side.toInt(), side.toInt(), Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        val middle = side / 2
        paint.color = Color.WHITE
        canvas.drawCircle(middle, middle, middle, paint)
        val inner = middle - side * 0.05f
        paint.color = LEAF
        canvas.drawCircle(middle, middle, inner, paint)
        canvas.clipPath(Path().apply { addCircle(middle, middle, inner, Path.Direction.CW) })
        val edge = if (photo != null) 0f else side * 0.16f
        canvas.drawBitmap(drawn, null, RectF(edge, edge, side - edge, side - edge), paint)
        return bitmap
    }

    /** The faces of the others, each a little over the one before. */
    private fun row(context: Context): Bitmap? {
        val faces = others.mapNotNull { round(context, it, 26f) }
        if (faces.isEmpty()) return null
        val side = faces.first().width
        val step = (side * 0.78f).toInt()
        val bitmap = Bitmap.createBitmap(side + step * (faces.size - 1), side, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        faces.forEachIndexed { i, face -> canvas.drawBitmap(face, (step * i).toFloat(), 0f, null) }
        return bitmap
    }

    /** The middle of a thumbnail, which is small already. */
    private fun photoOf(face: Face): Bitmap? {
        val whole = face.photo?.let { BitmapFactory.decodeFile(it) } ?: return null
        val side = minOf(whole.width, whole.height)
        return Bitmap.createBitmap(
            whole, (whole.width - side) / 2, (whole.height - side) / 2, side, side,
        )
    }

    private fun pictureOf(context: Context, face: Face): Bitmap? {
        val name = face.picture ?: return null
        return context.assets.open("flutter_assets/assets/pictures/$name.webp")
            .use { BitmapFactory.decodeStream(it) }
    }

    private fun RemoteViews.setPicture(id: Int, bitmap: Bitmap?) {
        show(id, bitmap != null)
        if (bitmap != null) setImageViewBitmap(id, bitmap)
    }

    private fun RemoteViews.show(id: Int, isShown: Boolean) =
        setViewVisibility(id, if (isShown) View.VISIBLE else View.GONE)

    private fun RemoteViews.setWords(id: Int, words: String, size: Float) {
        setTextViewText(id, words)
        setTextViewTextSize(id, TypedValue.COMPLEX_UNIT_DIP, size)
    }

    companion object {
        /** Whether Android draws a frame around the card. */
        val isFramed = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S

        /** What Android's frame takes from the width of the screen, in dp. */
        private const val FRAME = 104
        private const val MOST = 4

        // As PlantColours in theme.dart.
        private const val SKY = 0xFF1F6B45.toInt()
        private const val HILL = 0xFF164F33.toInt()
        private const val LEAF = 0xFFDDEEDC.toInt()

        private fun densityOf(context: Context) = context.resources.displayMetrics.density

        /** How much larger the user wants words, as far as there is room. */
        private fun scaleOf(context: Context, most: Float) =
            context.resources.configuration.fontScale.coerceIn(0.85f, most)

        private fun JSONObject.word(name: String): String? =
            if (isNull(name)) null else optString(name).ifEmpty { null }
    }
}
