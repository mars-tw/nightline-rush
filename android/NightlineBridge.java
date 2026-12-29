package com.godot.game;

import android.annotation.SuppressLint;
import android.app.Activity;
import android.os.Bundle;
import android.os.Handler;
import android.os.HandlerThread;
import android.os.Looper;
import android.os.SystemClock;
import android.util.AtomicFile;
import android.util.Log;
import android.webkit.RenderProcessGoneDetail;
import android.webkit.WebResourceRequest;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;

import com.google.ads.mediation.admob.AdMobAdapter;
import com.google.android.gms.ads.AdError;
import com.google.android.gms.ads.AdRequest;
import com.google.android.gms.ads.FullScreenContentCallback;
import com.google.android.gms.ads.LoadAdError;
import com.google.android.gms.ads.MobileAds;
import com.google.android.gms.ads.RequestConfiguration;
import com.google.android.gms.ads.rewarded.RewardedAd;
import com.google.android.gms.ads.rewarded.RewardedAdLoadCallback;
import com.google.android.ump.ConsentInformation;
import com.google.android.ump.ConsentRequestParameters;
import com.google.android.ump.UserMessagingPlatform;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileNotFoundException;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.LinkOption;
import java.util.ArrayDeque;
import java.util.UUID;

/**
 * Nightline.swift 的 Android 對應版，只含單機功能。
 * 與遊戲透過 user:// 下兩個 JSON 檔溝通，比賽運算在系統 WebView 執行隨程式附上的腳本。
 * 只有玩家自己選擇看獎勵廣告時才連網（Google AdMob，非個人化）。不接受任何下載的程式碼。
 * 狀態只在 bridge 執行緒存取，WebView 只在主執行緒存取。
 */
final class NightlineBridge {
	private static final String TAG = "Nightline";
	private static final long POLL_MS = 8;
	private static final long STEP_MS = 50;

	private interface Reply { void accept(String value); }
	private static final int KEEP = 0, RACE = 1, STATE = 2;
	private static final class Packet {
		final int kind;
		final String text;
		Packet(int kind, String text) { this.kind = kind; this.text = text; }
	}
	private static final class Job {
		final JSONObject action;
		final String done;
		Job(JSONObject action, String done) { this.action = action; this.done = done; }
	}

	private final Activity activity;
	private final File output, outputTemp, request, claimed;
	private final AtomicFile career;
	private final Handler main = new Handler(Looper.getMainLooper());
	private final HandlerThread thread = new HandlerThread("NightlineBridge");
	private final Handler bridge;

	// 主執行緒
	private WebView engine;
	private boolean engineReady;
	private final ArrayDeque<Runnable> waiting = new ArrayDeque<>();
	private RewardedAd rewarded;
	private boolean adsStarted, loadingAd, adOnScreen;

	// bridge 執行緒
	private final ArrayDeque<Packet> pending = new ArrayDeque<>();
	private final ArrayDeque<Job> jobs = new ArrayDeque<>();
	private final Runnable tick = this::poll;
	private boolean saving;
	private boolean active, started, waitingForScene, stepping, paused;
	private long nextStep;
	private int mask, epoch, failures;

	NightlineBridge(Activity activity) {
		this.activity = activity;
		File folder = activity.getFilesDir();
		output = new File(folder, "nightline_out.json");
		outputTemp = new File(folder, "nightline_out.tmp");
		request = new File(folder, "nightline_req.json");
		claimed = new File(folder, "nightline_req.work");
		career = new AtomicFile(new File(folder, "nightline-career-v1.json"));
		thread.start();
		bridge = new Handler(thread.getLooper());
		bridge.post(() -> {
			output.delete();
			outputTemp.delete();
			request.delete();
			claimed.delete();
		});
	}

	void resume() {
		bridge.post(() -> {
			if (active) return;
			active = true;
			// 背景停留的時間不能一次補算。
			if (nextStep > 0) nextStep = Math.max(nextStep, SystemClock.uptimeMillis());
			if (!adOnScreen) emit(KEEP, "{\"type\":\"audioResume\"}");
			poll();
		});
	}

	void pause() { bridge.post(() -> active = false); }

	void destroy() {
		bridge.post(() -> { active = false; thread.quitSafely(); });
		if (engine != null) { engine.destroy(); engine = null; engineReady = false; }
	}

	private void poll() {
		if (!active) return;
		try {
			deliver();
			receive();
			advance();
		} catch (RuntimeException error) {
			Log.e(TAG, "bridge", error);
		}
		bridge.removeCallbacks(tick);
		bridge.postDelayed(tick, POLL_MS);
	}

	// 遊戲讀完並刪掉前一個檔案後，才放下一個。
	private void deliver() {
		if (pending.isEmpty() || output.exists()) return;
		try {
			try (FileOutputStream stream = new FileOutputStream(outputTemp)) {
				stream.write(pending.peekFirst().text.getBytes(StandardCharsets.UTF_8));
			}
			if (outputTemp.renameTo(output)) pending.removeFirst();
		} catch (IOException error) {
			Log.w(TAG, "write", error);
		}
	}

	private void emit(int kind, String text) {
		Packet last = pending.peekLast();
		if (kind == STATE && last != null && last.kind == STATE) pending.removeLast();
		pending.addLast(new Packet(kind, text));
	}

	private void emit(String type) { emit("error".equals(type) ? RACE : KEEP, "{\"type\":\"" + type + "\"}"); }

	private void receive() {
		if (!request.exists() || !request.renameTo(claimed)) return;
		JSONObject a;
		try {
			a = new JSONObject(read(new FileInputStream(claimed)));
		} catch (IOException | JSONException error) {
			Log.w(TAG, "request", error);
			return;
		} finally {
			claimed.delete();
		}
		switch (a.optString("op")) {
			case "config":
				emit(KEEP, "{\"type\":\"config\",\"site\":\"https://mars-tw.github.io/nightline-rush\",\"deviceAds\":true,\"frameProbe\":"
						+ activity.getResources().getBoolean(R.bool.nightline_frame_probe) + "}");
				// 選單出現後先把運算核心準備好，第一次開賽就不用等。
				call("typeof NL.tick", value -> { });
				break;
			case "deviceCareer":
				JSONObject action = a.optJSONObject("action");
				// 發券只由下面的廣告回呼觸發，遊戲端送來的一律不收。
				if (action != null && "adReward".equals(action.optString("op"))) failCareer("invalid");
				else if (action != null) career(action, null);
				break;
			case "race":
				JSONObject run = a.optJSONObject("run");
				if (run != null) begin("NL.solo(" + run + ")");
				break;
			case "input":
				if (!started) return;
				if (a.optBoolean("ready")) waitingForScene = false;
				mask = a.optInt("mask", 0);
				break;
			case "hold":
				// 離開暫停畫面，遊戲會重新倒數三秒。
				paused = false;
				if (started && !waitingForScene) nextStep = SystemClock.uptimeMillis() + 3000;
				break;
			case "pause":
				paused = true;
				break;
			case "shown":
				// 只有 iPhone 有原生的載入畫面要收。
				break;
			case "stop":
				stop();
				break;
			case "prepareAd":
				main.post(this::prepareAd);
				break;
			case "ad":
				if ("device".equals(a.optString("intent"))) main.post(this::showAd);
				else emit("adUnavailable");
				break;
			case "shareShot":
				String fileName = a.optString("name");
				main.post(() -> shareShot(fileName));
				break;
			case "privacy":
				main.post(this::privacyOptions);
				break;
			default:
				break;
		}
	}

	// 以下廣告流程都在主執行緒。先確認同意狀態，再啟動 SDK 並載入一支廣告。
	private void prepareAd() {
		if (loadingAd || adOnScreen) return;
		loadingAd = true;
		rewarded = null;
		try {
			ConsentInformation consent = UserMessagingPlatform.getConsentInformation(activity);
			Runnable next = () -> {
				if (consent.canRequestAds()) startAds();
				else adFailed();
			};
			consent.requestConsentInfoUpdate(activity, new ConsentRequestParameters.Builder().build(),
					() -> UserMessagingPlatform.loadAndShowConsentFormIfRequired(activity, error -> next.run()),
					error -> next.run());
		} catch (RuntimeException error) {
			Log.w(TAG, "consent", error);
			adFailed();
		}
	}

	private void startAds() {
		if (adsStarted) {
			loadAd();
			return;
		}
		MobileAds.setRequestConfiguration(new RequestConfiguration.Builder()
				.setMaxAdContentRating(RequestConfiguration.MAX_AD_CONTENT_RATING_G).build());
		MobileAds.initialize(activity, status -> main.post(() -> {
			adsStarted = true;
			loadAd();
		}));
	}

	private void loadAd() {
		Bundle extras = new Bundle();
		extras.putString("npa", "1");
		AdRequest ask = new AdRequest.Builder().addNetworkExtrasBundle(AdMobAdapter.class, extras).build();
		RewardedAd.load(activity, activity.getString(R.string.nightline_ad_unit), ask, new RewardedAdLoadCallback() {
			@Override
			public void onAdLoaded(RewardedAd loaded) {
				loadingAd = false;
				rewarded = loaded;
				bridge.post(() -> emit("adReady"));
			}

			@Override
			public void onAdFailedToLoad(LoadAdError error) {
				Log.w(TAG, "ad load " + error.getCode());
				adFailed();
			}
		});
	}

	private void adFailed() {
		loadingAd = false;
		rewarded = null;
		bridge.post(() -> emit("adUnavailable"));
	}

	private void showAd() {
		RewardedAd ad = rewarded;
		if (ad == null || adOnScreen) {
			adFailed();
			return;
		}
		rewarded = null;
		adOnScreen = true;
		final boolean[] earned = {false};
		ad.setFullScreenContentCallback(new FullScreenContentCallback() {
			@Override
			public void onAdDismissedFullScreenContent() {
				adOnScreen = false;
				bridge.post(() -> emit(KEEP, "{\"type\":\"adDismissed\",\"earned\":" + earned[0] + "}"));
			}

			@Override
			public void onAdFailedToShowFullScreenContent(AdError error) {
				adOnScreen = false;
				adFailed();
			}
		});
		ad.show(activity, item -> {
			// 同一支廣告只入帳一次。先寫進存檔，成功後才通知遊戲。
			if (earned[0] || item.getAmount() < 1) return;
			earned[0] = true;
			bridge.post(() -> {
				try {
					career(new JSONObject().put("op", "adReward"), "{\"type\":\"reward\",\"intent\":\"device\"}");
				} catch (JSONException error) {
					failCareer("save");
				}
			});
		});
	}

	private void privacyOptions() {
		ConsentInformation consent = UserMessagingPlatform.getConsentInformation(activity);
		Runnable open = () -> {
			if (consent.getPrivacyOptionsRequirementStatus() != ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED) {
				note("privacy_unneeded");
				return;
			}
			UserMessagingPlatform.showPrivacyOptionsForm(activity, error -> {
				if (error != null) note("privacy");
			});
		};
		consent.requestConsentInfoUpdate(activity, new ConsentRequestParameters.Builder().build(), open::run,
				error -> note("privacy_network"));
	}

	private void shareShot(String name) {
		if (!name.matches("NL_[0-9]+_[0-9]+[.]png") || activity.isFinishing()) return;
		try {
			File shot = new File(new File(activity.getFilesDir(), "shots35"), name);
			if (!shot.isFile()) { note("share_failed"); return; }
			android.net.Uri uri = androidx.core.content.FileProvider.getUriForFile(activity,
					activity.getPackageName() + ".shots35", shot);
			android.content.Intent send = new android.content.Intent(android.content.Intent.ACTION_SEND);
			send.setType("image/png");
			send.putExtra(android.content.Intent.EXTRA_STREAM, uri);
			send.setClipData(android.content.ClipData.newRawUri("Nightline", uri));
			send.addFlags(android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION);
			activity.startActivity(android.content.Intent.createChooser(send, null));
		} catch (RuntimeException unavailable) { note("share_failed"); }
	}

	private void note(String text) {
		bridge.post(() -> emit(KEEP, "{\"type\":\"message\",\"message\":" + JSONObject.quote(text) + "}"));
	}

	private void stop() {
		epoch++;
		started = waitingForScene = stepping = paused = false;
		nextStep = 0;
		mask = failures = 0;
		// 只丟掉這場比賽的畫面。已經存好的成績和廣告結果一定要送到遊戲。
		pending.removeIf(packet -> packet.kind != KEEP);
	}

	private void begin(String script) {
		stop();
		final int id = epoch;
		call(script, value -> {
			if (id != epoch) return;
			String start = string(value);
			if (start == null) {
				emit(RACE, "{\"type\":\"error\",\"message\":\"simulation\"}");
				return;
			}
			started = waitingForScene = true;
			emit(RACE, start);
		});
	}

	// 與 iPhone 版相同：場景就緒後倒數三秒，之後每 50 毫秒推進一格。
	private void advance() {
		if (!started || waitingForScene || stepping || paused) return;
		long now = SystemClock.uptimeMillis();
		if (nextStep == 0) nextStep = now + 3000;
		if (now < nextStep) return;
		nextStep = now - nextStep > 250 ? now + STEP_MS : nextStep + STEP_MS;
		stepping = true;
		final int id = epoch;
		call("NL.tick(" + mask + ")", value -> {
			if (id != epoch) return;
			stepping = false;
			try {
				JSONObject step = new JSONObject(value);
				JSONArray packets = step.getJSONArray("packets");
				for (int i = 0; i < packets.length(); i++) {
					String text = packets.getString(i);
					emit(text.startsWith("{\"type\":\"state\"") ? STATE : RACE, text);
				}
				failures = 0;
				if (step.optBoolean("end")) started = false;
			} catch (JSONException error) {
				Log.w(TAG, "step", error);
				if (++failures >= 3) {
					stop();
					emit("error");
				}
			}
		});
	}

	// 讀取或寫入失敗時保留原存檔，不以新車庫覆蓋。
	// 一次只做一筆。廣告發券和遊戲請求同時進來時，後一筆要讀到前一筆存好的內容。
	private void career(JSONObject action, String done) {
		jobs.addLast(new Job(action, done));
		nextCareer();
	}

	private void nextCareer() {
		if (saving || jobs.isEmpty()) return;
		saving = true;
		Job job = jobs.removeFirst();
		runCareer(job.action, job.done);
	}

	private void careerDone(int kind, String text) {
		if (!saving) return;
		saving = false;
		emit(kind, text);
		nextCareer();
	}

	// AtomicFile may restore an interrupted write from .bak inside openRead().
	// Only a confirmed absence is a new player. An unreadable save stays intact.
	private static String readCareer(AtomicFile file, boolean importing) throws IOException {
		final FileInputStream stream;
		try {
			stream = file.openRead();
		} catch (FileNotFoundException missing) {
			File base = file.getBaseFile();
			File parent = base.getParentFile();
			if (parent != null && parent.isDirectory() &&
					Files.notExists(base.toPath(), LinkOption.NOFOLLOW_LINKS) &&
					Files.notExists(new File(base.getPath() + ".bak").toPath(), LinkOption.NOFOLLOW_LINKS) &&
					Files.notExists(new File(base.getPath() + ".new").toPath(), LinkOption.NOFOLLOW_LINKS)) {
				return "";
			}
			throw missing;
		}
		String text = read(stream);
		File backup = new File(file.getBaseFile().getPath() + ".bak");
		File pending = new File(file.getBaseFile().getPath() + ".new");
		if (!Files.notExists(backup.toPath(), LinkOption.NOFOLLOW_LINKS) ||
				!Files.notExists(pending.toPath(), LinkOption.NOFOLLOW_LINKS)) {
			throw new IOException("Unresolved career backup");
		}
		String trimmed = text.trim();
		if (!importing && (!trimmed.startsWith("{") || !trimmed.endsWith("}"))) {
			throw new IOException("Invalid career data");
		}
		return text;
	}

	private void runCareer(JSONObject action, String done) {
		String old = "";
		boolean deleting = "delete".equals(action.optString("op"));
		// An explicit import validates the replacement in NL.career. The file must
		// still be readable and recovery must be complete before we can replace it.
		boolean importing = "import".equals(action.optString("op"));
		try {
			old = readCareer(career, importing);
			if (!importing && !old.isEmpty()) {
				JSONObject snapshot = new JSONObject(old);
				int version = snapshot.getInt("version");
				if ((version != 1 && version != 2) || snapshot.getJSONArray("cars").length() == 0 ||
						snapshot.getString("car").isEmpty()) {
					throw new IOException("Invalid career structure");
				}
			}
		} catch (IOException | JSONException | SecurityException error) {
			Log.w(TAG, "career read", error);
			careerDone(KEEP, careerError("save"));
			return;
		}
		final String before = old;
		String script = "NL.career(" + JSONObject.quote(old) + "," + action + "," + JSONObject.quote(UUID.randomUUID().toString())
				+ "," + System.currentTimeMillis() + ")";
		call(script, value -> {
			try {
				JSONObject result = new JSONObject(value);
				if (result.has("error")) {
					careerDone(KEEP, careerError(result.getString("error")));
					return;
				}
				String data = result.getString("data");
				if (deleting) career.delete();
				else if (data.isEmpty()) throw new IOException("empty save");
				else if (!data.equals(before)) {
					try {
						save(data);
					} catch (IOException error) {
						// 讀得到卻寫不進去，幾乎都是空間滿了。原存檔不動。
						Log.w(TAG, "career write", error);
						careerDone(KEEP, careerError("space"));
						return;
					}
				}
				careerDone(KEEP, done == null ? result.getString("packet") : done);
			} catch (JSONException | IOException error) {
				Log.w(TAG, "career", error);
				careerDone(KEEP, careerError("save"));
			}
		});
	}

	private void save(String data) throws IOException {
		FileOutputStream stream = career.startWrite();
		try {
			stream.write(data.getBytes(StandardCharsets.UTF_8));
			career.finishWrite(stream);
		} catch (IOException error) {
			career.failWrite(stream);
			throw error;
		}
	}

	private static String careerError(String code) {
		return "{\"type\":\"deviceResult\",\"payload\":{\"error\":" + JSONObject.quote(code) + "}}";
	}

	private void failCareer(String code) { emit(KEEP, careerError(code)); }

	/** 在主執行緒執行腳本，結果交回 bridge 執行緒。 */
	private void call(String script, Reply reply) {
		main.post(() -> {
			Runnable task = () -> {
				if (engine != null) engine.evaluateJavascript(script, value -> bridge.post(() -> reply.accept(value)));
			};
			if (!prepare()) bridge.post(() -> reply.accept("null"));
			else if (engineReady) task.run();
			else waiting.addLast(task);
		});
	}

	@SuppressLint("SetJavaScriptEnabled")
	private boolean prepare() {
		if (engine != null) return true;
		try {
			WebView view = new WebView(activity);
			WebSettings settings = view.getSettings();
			settings.setJavaScriptEnabled(true);
			settings.setAllowFileAccess(false);
			settings.setAllowContentAccess(false);
			settings.setGeolocationEnabled(false);
			String source = read(activity.getResources().openRawResource(R.raw.nightline_engine));
			view.setWebViewClient(new WebViewClient() {
				@Override
				public boolean shouldOverrideUrlLoading(WebView web, WebResourceRequest target) { return true; }

				@Override
				public void onPageFinished(WebView web, String url) {
					if (web != engine || engineReady) return;
					web.evaluateJavascript(source + "\n;typeof NL", value -> {
						if (web != engine) return;
						engineReady = true;
						while (!waiting.isEmpty()) waiting.removeFirst().run();
					});
				}

				@Override
				public boolean onRenderProcessGone(WebView web, RenderProcessGoneDetail detail) {
					Log.w(TAG, "simulation process ended");
					if (web == engine) {
						engine = null;
						engineReady = false;
						waiting.clear();
						bridge.post(() -> {
							boolean racing = started || stepping;
							stop();
							if (racing) emit("error");
							// 運算核心被系統收走，正在存的那一筆不會再有回音。
							careerDone(KEEP, careerError("save"));
						});
					}
					web.destroy();
					return true;
				}
			});
			engine = view;
			view.loadDataWithBaseURL(null, "<!doctype html><title>NL</title>", "text/html", "utf-8", null);
			return true;
		} catch (IOException | RuntimeException error) {
			// 系統 WebView 停用或正在更新時會走到這裡，下次操作會再試。
			Log.e(TAG, "WebView unavailable", error);
			engine = null;
			return false;
		}
	}

	private static String string(String value) {
		try {
			Object parsed = new JSONArray("[" + value + "]").get(0);
			return parsed instanceof String ? (String) parsed : null;
		} catch (JSONException error) {
			return null;
		}
	}

	private static String read(InputStream source) throws IOException {
		try (InputStream in = source; ByteArrayOutputStream out = new ByteArrayOutputStream()) {
			byte[] buffer = new byte[16384];
			for (int n; (n = in.read(buffer)) >= 0; ) out.write(buffer, 0, n);
			return StandardCharsets.UTF_8.newDecoder().decode(ByteBuffer.wrap(out.toByteArray())).toString();
		}
	}
}
