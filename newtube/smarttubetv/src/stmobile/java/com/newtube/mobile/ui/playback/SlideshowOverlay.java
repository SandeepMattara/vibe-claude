package com.newtube.mobile.ui.playback;

import android.animation.Animator;
import android.animation.AnimatorListenerAdapter;
import android.animation.AnimatorSet;
import android.animation.ObjectAnimator;
import android.app.Activity;
import android.content.Context;
import android.graphics.Color;
import android.net.Uri;
import android.os.Handler;
import android.os.Looper;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowManager;
import android.widget.FrameLayout;
import android.widget.ImageButton;
import android.widget.ImageView;

import androidx.annotation.NonNull;
import androidx.annotation.Nullable;

import com.bumptech.glide.Glide;
import com.bumptech.glide.load.engine.DiskCacheStrategy;
import com.liskovsoft.smartyoutubetv2.tv.R;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Random;

/**
 * Displays a full-screen photo slideshow overlay while audio plays.
 *
 * <p>The overlay covers the entire window (not just the video area) so portrait photos
 * are shown full-height without cropping. Uses FIT_CENTER so the full photo is always
 * visible with black bars on the sides if needed.</p>
 *
 * <p>Transition effects: crossfade, slide, zoom (Ken Burns), or random mix.</p>
 */
final class SlideshowOverlay {

    /** Transition style for switching between photos. */
    enum Transition {
        CROSSFADE,
        SLIDE_LEFT,
        SLIDE_RIGHT,
        ZOOM_IN,
        ZOOM_OUT,
        RANDOM
    }

    interface Callback {
        void onSlideshowStopped();
    }

    private final Context mContext;
    /** The full-screen overlay container we create and add to the window's decor. */
    private final FrameLayout mOverlay;
    private final ImageView mImageA;
    private final ImageView mImageB;
    private final ImageButton mStopButton;
    private final Handler mHandler = new Handler(Looper.getMainLooper());
    private final List<Uri> mPhotos = new ArrayList<>();
    private final Random mRandom = new Random();
    private int mCurrentIndex;
    private int mIntervalMs;
    private Transition mTransition = Transition.RANDOM;
    private boolean mRunning;
    private boolean mScreenOn = true;

    @Nullable
    private Callback mCallback;

    /**
     * @param activity the hosting Activity (used to add overlay to the decor view)
     */
    SlideshowOverlay(@NonNull Activity activity) {
        mContext = activity;

        // Create a full-screen overlay that sits on top of everything
        mOverlay = new FrameLayout(activity);
        mOverlay.setBackgroundColor(Color.BLACK);
        mOverlay.setClickable(true); // consume touches so player controls don't show through

        // Two stacked ImageViews for transitions — FIT_CENTER keeps the full photo visible
        mImageA = new ImageView(activity);
        mImageA.setScaleType(ImageView.ScaleType.FIT_CENTER);
        mImageA.setLayoutParams(new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        mImageA.setBackgroundColor(Color.BLACK);

        mImageB = new ImageView(activity);
        mImageB.setScaleType(ImageView.ScaleType.FIT_CENTER);
        mImageB.setLayoutParams(new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        mImageB.setBackgroundColor(Color.BLACK);
        mImageB.setAlpha(0f);

        // Stop button — top-right with semi-transparent background
        mStopButton = new ImageButton(activity);
        mStopButton.setImageResource(R.drawable.ic_slideshow_stop);
        mStopButton.setColorFilter(Color.WHITE);
        mStopButton.setBackgroundColor(0x66000000);
        int btnSize = dpToPx(activity, 48);
        FrameLayout.LayoutParams stopLp = new FrameLayout.LayoutParams(btnSize, btnSize);
        stopLp.gravity = Gravity.TOP | Gravity.END;
        stopLp.topMargin = dpToPx(activity, 40); // below status bar
        stopLp.rightMargin = dpToPx(activity, 16);
        mStopButton.setLayoutParams(stopLp);
        mStopButton.setOnClickListener(v -> stop());

        mOverlay.addView(mImageA);
        mOverlay.addView(mImageB);
        mOverlay.addView(mStopButton);
    }

    void setCallback(@Nullable Callback callback) {
        mCallback = callback;
    }

    void setTransition(@NonNull Transition transition) {
        mTransition = transition;
    }

    /**
     * Start the slideshow with the given photos.
     */
    void start(@NonNull List<Uri> photos, int intervalMs, boolean crossfade) {
        if (photos.isEmpty()) return;

        mPhotos.clear();
        mPhotos.addAll(photos);
        Collections.shuffle(mPhotos);
        mCurrentIndex = 0;
        mIntervalMs = intervalMs;
        if (!crossfade) {
            mTransition = Transition.CROSSFADE; // basic crossfade as default
        }
        mRunning = true;

        // Add overlay to the window's decor view (full screen)
        if (mContext instanceof Activity) {
            Activity activity = (Activity) mContext;
            ViewGroup decor = (ViewGroup) activity.getWindow().getDecorView();
            decor.addView(mOverlay, new FrameLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
            // Keep screen on during slideshow
            activity.getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        }

        // Show first photo immediately
        showPhoto(mPhotos.get(0), mImageA);
        mImageA.setAlpha(1f);
        mImageA.setScaleX(1f);
        mImageA.setScaleY(1f);
        mImageA.setTranslationX(0f);
        mImageB.setAlpha(0f);

        // Schedule next
        mHandler.postDelayed(mAdvanceRunnable, mIntervalMs);
    }

    void stop() {
        mRunning = false;
        mHandler.removeCallbacks(mAdvanceRunnable);

        // Cancel any running animations
        mImageA.animate().cancel();
        mImageB.animate().cancel();

        // Clear Glide requests
        try {
            Glide.with(mContext).clear(mImageA);
            Glide.with(mContext).clear(mImageB);
        } catch (Exception ignored) {
        }

        // Remove overlay from decor
        if (mContext instanceof Activity) {
            Activity activity = (Activity) mContext;
            ViewGroup decor = (ViewGroup) activity.getWindow().getDecorView();
            decor.removeView(mOverlay);
            activity.getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        }

        mPhotos.clear();

        if (mCallback != null) {
            mCallback.onSlideshowStopped();
        }
    }

    boolean isRunning() {
        return mRunning;
    }

    void onScreenOff() {
        mScreenOn = false;
        mHandler.removeCallbacks(mAdvanceRunnable);
    }

    void onScreenOn() {
        mScreenOn = true;
        if (mRunning) {
            mHandler.postDelayed(mAdvanceRunnable, mIntervalMs);
        }
    }

    // ---- Transition effects ----

    private Transition pickTransition() {
        if (mTransition != Transition.RANDOM) return mTransition;
        Transition[] options = {
                Transition.CROSSFADE,
                Transition.SLIDE_LEFT,
                Transition.SLIDE_RIGHT,
                Transition.ZOOM_IN,
                Transition.ZOOM_OUT
        };
        return options[mRandom.nextInt(options.length)];
    }

    private void applyTransition(ImageView incoming, ImageView outgoing, Transition effect) {
        int duration = 1000;
        int width = mOverlay.getWidth();
        if (width <= 0) width = mOverlay.getResources().getDisplayMetrics().widthPixels;

        // Reset incoming state
        incoming.setAlpha(0f);
        incoming.setScaleX(1f);
        incoming.setScaleY(1f);
        incoming.setTranslationX(0f);

        switch (effect) {
            case SLIDE_LEFT:
                incoming.setTranslationX(width);
                incoming.setAlpha(1f);
                incoming.animate().translationX(0f).setDuration(duration).start();
                outgoing.animate().translationX(-width).setDuration(duration)
                        .withEndAction(() -> {
                            outgoing.setAlpha(0f);
                            outgoing.setTranslationX(0f);
                        }).start();
                break;

            case SLIDE_RIGHT:
                incoming.setTranslationX(-width);
                incoming.setAlpha(1f);
                incoming.animate().translationX(0f).setDuration(duration).start();
                outgoing.animate().translationX(width).setDuration(duration)
                        .withEndAction(() -> {
                            outgoing.setAlpha(0f);
                            outgoing.setTranslationX(0f);
                        }).start();
                break;

            case ZOOM_IN:
                incoming.setScaleX(0.5f);
                incoming.setScaleY(0.5f);
                incoming.animate().alpha(1f).scaleX(1f).scaleY(1f)
                        .setDuration(duration).start();
                outgoing.animate().alpha(0f).setDuration(duration).start();
                break;

            case ZOOM_OUT:
                incoming.setScaleX(1.3f);
                incoming.setScaleY(1.3f);
                incoming.animate().alpha(1f).scaleX(1f).scaleY(1f)
                        .setDuration(duration).start();
                outgoing.animate().alpha(0f).scaleX(0.7f).scaleY(0.7f)
                        .setDuration(duration)
                        .withEndAction(() -> {
                            outgoing.setScaleX(1f);
                            outgoing.setScaleY(1f);
                        }).start();
                break;

            case CROSSFADE:
            default:
                incoming.animate().alpha(1f).setDuration(duration).start();
                outgoing.animate().alpha(0f).setDuration(duration).start();
                break;
        }
    }

    private final Runnable mAdvanceRunnable = new Runnable() {
        @Override
        public void run() {
            if (!mRunning || !mScreenOn) return;

            mCurrentIndex = (mCurrentIndex + 1) % mPhotos.size();
            Uri next = mPhotos.get(mCurrentIndex);

            boolean aVisible = mImageA.getAlpha() >= 0.5f;
            ImageView incoming = aVisible ? mImageB : mImageA;
            ImageView outgoing = aVisible ? mImageA : mImageB;

            // Load next photo into the hidden view, then animate
            showPhoto(next, incoming);
            applyTransition(incoming, outgoing, pickTransition());

            mHandler.postDelayed(this, mIntervalMs);
        }
    };

    private void showPhoto(@NonNull Uri uri, @NonNull ImageView target) {
        Glide.with(mContext)
                .load(uri)
                .diskCacheStrategy(DiskCacheStrategy.NONE)
                .fitCenter()
                .into(target);
    }

    private static int dpToPx(Context context, int dp) {
        return (int) (dp * context.getResources().getDisplayMetrics().density + 0.5f);
    }
}
