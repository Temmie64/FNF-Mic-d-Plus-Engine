package states.micup;

import backend.WeekData;
import backend.Highscore;
import backend.Song;
import backend.SongChecker;
import backend.SongChecker.SongCheckReport;
import backend.SongChecker.SongCheckSeverity;
import backend.SongLoadMetrics;
import haxe.Timer;
import backend.AccuracyTools;
import objects.HealthIcon;
import objects.MusicPlayerPsychHost;
import objects.MusicPlayerPsych;
import options.GameplayChangersSubstate;
import substates.ChartType;
import substates.ResetScoreSubState;
import mobile.input.TouchScrollHandler;
import flixel.math.FlxMath;
import flixel.addons.display.FlxBackdrop;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxAxes;
import flixel.util.FlxDestroyUtil;
import flixel.util.FlxGradient;
import openfl.utils.Assets;
#if (MODS_ALLOWED && sys)
import sys.FileSystem;
import sys.io.File;
import haxe.io.Path;
#end
#if (MODS_ALLOWED && sys && !mobile)
import objects.ModImportOverlay;
#end
import haxe.Json;

class FreeplayStateMicUp extends MusicBeatState implements MusicPlayerPsychHost
{
	var songs:Array<SongMetadataPsych> = [];

	var selector:FlxText;

	private static var curSelected:Int = 0;

	var lerpSelected:Float = 0;
	var curDifficulty:Int = -1;

	private static var lastDifficultyName:String = Difficulty.getDefault();

	var scoreBG:FlxSprite;
	var scoreText:FlxText;
	var diffText:FlxText;
	var lerpScore:Int = 0;
	var lerpRating:Float = 0;
	var intendedScore:Int = 0;
	var intendedRating:Float = 0;

	private var grpSongs:FlxTypedGroup<Alphabet>;
	private var curPlaying:Bool = false;

	private var iconArray:Array<HealthIcon> = [];

	var bg:FlxSprite;
	var checker:FlxBackdrop;
	var gradientBar:FlxSprite;
	var side:FlxSprite;
	var navi:FlxSprite;
	var disc:FlxSprite;
	var innerDiscTop:FlxSprite;
	var innerDiscBottom:FlxSprite;
	var discIcon:HealthIcon;
	var sprDifficulty:FlxSprite;
	var intendedColor:Int;
	var intendedCheckerColor:Int;
	var intendedBottomColor:Int;

	var missingTextBG:FlxSprite;
	var missingText:FlxText;

	var bottomString:String;
	var bottomText:FlxText;
	var bottomBG:FlxSprite;

	var player:MusicPlayerPsych;
	var freeplayTouchInputBlockTime:Float = 0;
	var touchHandler:TouchScrollHandler = new TouchScrollHandler();
	#if (MODS_ALLOWED && sys && !mobile)
	var modImportOverlay:ModImportOverlay = null;
	#end

	override function create()
	{
		persistentUpdate = true;
		PlayState.isStoryMode = false;
		PlayState.isEndless = false;
		PlayState.isMarathon = false;
		PlayState.isFreeplay = true;
		PlayState.isSurvival = false;
		WeekData.reloadWeekFiles(false);

		#if DISCORD_ALLOWED
		// Updating Discord Rich Presence
		DiscordClient.changePresence(Language.getPhrase('freeplay.presence', 'In the Menus'), null);
		#end

		final accept:String = (controls.mobileC) ? "A" : "ACCEPT";
		final reject:String = (controls.mobileC) ? "B" : "BACK";

		if (WeekData.weeksList.length < 1)
		{
			FlxTransitionableState.skipNextTransIn = true;
			persistentUpdate = false;
			MusicBeatState.switchStateFactory(() -> new states.ErrorState(Language.getPhrase('freeplay.errors.no_weeks',
				'NO WEEKS ADDED FOR FREEPLAY\n\nPress {1} to go to the Week Editor Menu.\nPress {2} to return to Main Menu.', [accept, reject]),
				function() MusicBeatState.switchStateFactory(() -> new states.editors.WeekEditorState(), states.editors.WeekEditorState),
				function() MusicBeatState.switchState(states.MainMenuStateSelector.create())), states.ErrorState);
			return;
		}

		for (i in 0...WeekData.weeksList.length)
		{
			if (weekIsLocked(WeekData.weeksList[i]))
				continue;

			var leWeek:WeekData = WeekData.weeksLoaded.get(WeekData.weeksList[i]);
			var leSongs:Array<String> = [];
			var leChars:Array<String> = [];

			for (j in 0...leWeek.songs.length)
			{
				leSongs.push(leWeek.songs[j][0]);
				leChars.push(leWeek.songs[j][1]);
			}

			WeekData.setDirectoryFromWeek(leWeek);
			for (song in leWeek.songs)
			{
				var colors:Array<Int> = song[2];
				var checkerColors:Array<Int> = song[3];
				var bottomColors:Array<Int> = song[4];
				var discTopColors:Array<Int> = song[5];
				var discBottomColors:Array<Int> = song[6];
				if (colors == null || colors.length < 3)
				{
					colors = [146, 113, 253];
				}
				if (checkerColors == null || checkerColors.length < 3)
					checkerColors = [0, 0, 0];
				if (bottomColors == null || bottomColors.length < 3)
					bottomColors = colors;
				if (discTopColors == null || discTopColors.length < 3)
					discTopColors = colors;
				if (discBottomColors == null || discBottomColors.length < 3)
					discBottomColors = colors;
				addSong(song[0], i, song[1], FlxColor.fromRGB(colors[0], colors[1], colors[2]),
				FlxColor.fromRGB(checkerColors[0], checkerColors[1], checkerColors[2]),
				FlxColor.fromRGB(bottomColors[0], bottomColors[1], bottomColors[2]),
				FlxColor.fromRGB(discTopColors[0], discTopColors[1], discTopColors[2]),
				FlxColor.fromRGB(discBottomColors[0], discBottomColors[1], discBottomColors[2]));
			}
		}
		Mods.loadTopMod();
		if (curSelected < 0 || curSelected >= songs.length)
			curSelected = 0;

		bg = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.antialiasing = ClientPrefs.data.antialiasing;
		add(bg);
		bg.screenCenter();

		gradientBar = FlxGradient.createGradientFlxSprite(Math.round(FlxG.width), 512,
			[0x00FF0000, 0x55FFBDF8, 0xAAFFFDF3], 1, 90, true);
		gradientBar.y = FlxG.height - gradientBar.height;
		gradientBar.scrollFactor.set();
		add(gradientBar);

		checker = new FlxBackdrop(Paths.image('MicUp/Free_Checker'), FlxAxes.XY);
		checker.scrollFactor.set(0, 0.07);
		add(checker);

		side = new FlxSprite().loadGraphic(Paths.image('MicUp/Free_Bottom'));
		side.scrollFactor.set(0, 0);
		side.antialiasing = ClientPrefs.data.antialiasing;
		side.screenCenter();
		side.y = FlxG.height;
		add(side);

		navi = new FlxSprite().loadGraphic(Paths.image('MicUp/navi_Free'));
		navi.antialiasing = ClientPrefs.data.antialiasing;
		navi.scrollFactor.set();
		navi.screenCenter();
		navi.y = FlxG.height / 1.25;
		navi.x = FlxG.width / 1.05 - navi.width / 2;
		add(navi);

		var discAtlas = Paths.getSparrowAtlas('MicUp/Freeplay_Discs');
		disc = new FlxSprite(-200, 730);
		disc.frames = discAtlas;
		disc.animation.addByPrefix('spin', 'spin', 24);
		disc.animation.play('spin');
		disc.antialiasing = ClientPrefs.data.antialiasing;
		add(disc);

		innerDiscTop = new FlxSprite().loadGraphic(Paths.image('MicUp/innerDiscTop'));
		innerDiscTop.antialiasing = ClientPrefs.data.antialiasing;
		add(innerDiscTop);

		innerDiscBottom = new FlxSprite().loadGraphic(Paths.image('MicUp/innerDiscBottom'));
		innerDiscBottom.antialiasing = ClientPrefs.data.antialiasing;
		add(innerDiscBottom);

		grpSongs = new FlxTypedGroup<Alphabet>();
		add(grpSongs);

		for (i in 0...songs.length)
		{
			var songText:Alphabet = new Alphabet(90, 320, songs[i].songName, true);
			songText.targetY = i;
			grpSongs.add(songText);
			songText.scaleX = Math.min(1, 980 / songText.width);
			songText.snapToPosition();

			Mods.currentModDirectory = songs[i].folder;
			var icon:HealthIcon = new HealthIcon(songs[i].songCharacter);
			icon.sprTracker = songText;

			songText.visible = songText.active = songText.isMenuItem = false;
			icon.visible = icon.active = false;

			iconArray.push(icon);
			add(icon);
		}

		WeekData.setDirectoryFromWeek();

		sprDifficulty = new FlxSprite();
		var difficultyAtlas = Paths.getSparrowAtlas('MicUp/difficulties');
		sprDifficulty.frames = difficultyAtlas;
		sprDifficulty.animation.addByPrefix('noob', 'NOOB');
		sprDifficulty.animation.addByPrefix('easy', 'EASY');
		sprDifficulty.animation.addByPrefix('normal', 'NORMAL');
		sprDifficulty.animation.addByPrefix('hard', 'HARD');
		sprDifficulty.animation.addByPrefix('expert', 'EXPERT');
		sprDifficulty.animation.addByPrefix('insane', 'INSANE');
		sprDifficulty.animation.addByPrefix('crazy', 'CRAZY');
		sprDifficulty.animation.addByPrefix('flip', 'FLIP');
		sprDifficulty.animation.addByPrefix('fucked', 'FUCKED');
		sprDifficulty.animation.addByPrefix('hell', 'HELL');
		sprDifficulty.animation.addByPrefix('remix', 'REMIX');
		sprDifficulty.antialiasing = ClientPrefs.data.antialiasing;
		sprDifficulty.screenCenter(X);
		sprDifficulty.y = FlxG.height - sprDifficulty.height - 8;
		add(sprDifficulty);

		scoreText = new FlxText(0, 0, FlxG.width, "", 32);
		scoreText.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER);
		scoreText.setBorderStyle(OUTLINE, FlxColor.BLACK, 5, 1);
		scoreText.screenCenter(X);
		scoreText.y = sprDifficulty.y - 38;

		scoreBG = new FlxSprite(0, 0).makeGraphic(1, 66, FlxColor.BLACK);
		scoreBG.alpha = 0;
		add(scoreBG);

		diffText = new FlxText(0, scoreText.y + 36, FlxG.width, "", 24);
		diffText.font = scoreText.font;
		add(diffText);

		add(scoreText);
		Mods.currentModDirectory = songs[curSelected].folder;
		discIcon = new HealthIcon(songs[curSelected].songCharacter);
		discIcon.antialiasing = ClientPrefs.data.antialiasing;
		add(discIcon);

		missingTextBG = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
		missingTextBG.alpha = 0.6;
		missingTextBG.visible = false;
		add(missingTextBG);

		missingText = new FlxText(50, 0, FlxG.width - 100, '', 24);
		missingText.setFormat(Paths.font("vcr.ttf"), 24, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		missingText.scrollFactor.set();
		missingText.visible = false;
		add(missingText);

		bg.color = songs[curSelected].color;
		checker.color = songs[curSelected].checkerColor;
		side.color = songs[curSelected].bottomColor;
		innerDiscTop.color = songs[curSelected].discTopColor;
		innerDiscBottom.color = songs[curSelected].discBottomColor;
		intendedColor = bg.color;
		intendedCheckerColor = checker.color;
		intendedBottomColor = side.color;
		lerpSelected = curSelected;

		curDifficulty = Math.round(Math.max(0, Difficulty.defaultList.indexOf(lastDifficultyName)));

		final space:String = (controls.mobileC) ? "X" : "SPACE";
		final control:String = (controls.mobileC) ? "C" : "CTRL";
		final reset:String = (controls.mobileC) ? "Y" : "RESET";

		var leText:String = Language.getPhrase('freeplay.psych.tip', Language.getPhrase('freeplay_tip',
			'Press {1} to listen to the Song / Press {2} to open the Gameplay Changers Menu / Press {3} to Reset your Score and Accuracy.'),
			[space, control, reset]);
		#if (MODS_ALLOWED && sys && !mobile)
		leText += Language.getPhrase('freeplay.psych.desktop_mod_tip', ' / F5 reloads mods / drop a mod folder to import it.');
		#end
		bottomString = leText;

		var size:Int = 16;
		bottomText = new FlxText(5, 0, FlxG.width - 10, leText, size);
		bottomText.setFormat(Paths.font("vcr.ttf"), size, FlxColor.WHITE, CENTER);
		bottomText.wordWrap = true;
		bottomText.alignment = CENTER;
		bottomText.scrollFactor.set();

		var padding:Int = 8;
		bottomBG = new FlxSprite(0, 0).makeGraphic(FlxG.width, Std.int(bottomText.height + padding), 0xFF000000);
		bottomBG.alpha = 0.6;
		bottomBG.y = FlxG.height - bottomBG.height;
		bottomText.y = bottomBG.y + (bottomBG.height - bottomText.height) / 2;
		add(bottomBG);
		add(bottomText);

		player = new MusicPlayerPsych(this);
		add(player);

		changeSelection();
		updateTexts();

		addTouchPad('LEFT_FULL', 'A_B_C_X_Y_Z');
		addTouchPadCamera();
		if (touchPad != null)
			touchPad.updateTrackedButtons();
		freeplayTouchInputBlockTime = 0.12;
		super.create();

		FlxTween.tween(side, {y: FlxG.height - side.height * 2 / 3}, 0.5, {ease: FlxEase.quartInOut});
		disc.scale.x = 0;
		innerDiscTop.scale.x = 0;
		innerDiscBottom.scale.x = 0;
		FlxTween.tween(disc, {'scale.x': 1, y: 480, x: -25}, 0.5, {ease: FlxEase.quartInOut});
		FlxTween.tween(innerDiscTop, {'scale.x': 1, y: 480, x: -25}, 0.5, {ease: FlxEase.quartInOut});
		FlxTween.tween(innerDiscBottom, {'scale.x': 1, y: 480, x: -25}, 0.5, {ease: FlxEase.quartInOut});
		scoreText.alpha = 0;
		FlxTween.tween(scoreText, {alpha: 1}, 0.5, {ease: FlxEase.quartInOut});
		sprDifficulty.alpha = 0;
		FlxTween.tween(sprDifficulty, {alpha: 1}, 0.5, {ease: FlxEase.quartInOut});
		FlxTween.tween(diffText, {alpha: 1}, 0.5, {ease: FlxEase.quartInOut});
		FlxG.camera.zoom = 0.6;
		FlxG.camera.alpha = 0;
		FlxTween.tween(FlxG.camera, {zoom: 1, alpha: 1}, 0.5, {ease: FlxEase.quartInOut});

		#if (MODS_ALLOWED && sys && !mobile)
		FlxG.stage.window.onDropFile.add(onDropFile);
		#end
	}

	override function closeSubState()
	{
		changeSelection(0, false);
		persistentUpdate = true;
		super.closeSubState();
		removeTouchPad();
		addTouchPad('LEFT_FULL', 'A_B_C_X_Y_Z');
		addTouchPadCamera();
		if (touchPad != null)
			touchPad.updateTrackedButtons();
		freeplayTouchInputBlockTime = 0.12;
	}

	inline function touchActionReleased(button:Dynamic):Bool
	{
		return freeplayTouchInputBlockTime <= 0 && button != null && button.justReleased;
	}

	public function addSong(songName:String, weekNum:Int, songCharacter:String, color:Int, checkerColor:Int, bottomColor:Int, discTopColor:Int,
			discBottomColor:Int)
	{
		songs.push(new SongMetadataPsych(songName, weekNum, songCharacter, color, checkerColor, bottomColor, discTopColor, discBottomColor));
	}

	function weekIsLocked(name:String):Bool
	{
		var leWeek:WeekData = WeekData.weeksLoaded.get(name);
		return (!leWeek.startUnlocked
			&& leWeek.weekBefore.length > 0
			&& (!StoryMenuState.weekCompleted.exists(leWeek.weekBefore) || !StoryMenuState.weekCompleted.get(leWeek.weekBefore)));
	}

	var instPlaying:Int = -1;

	public static var vocals:FlxSound = null;
	public static var opponentVocals:FlxSound = null;

	var holdTime:Float = 0;

	var stopMusicPlay:Bool = false;

	public function musicPlayerControls():Controls
		return controls;

	public function musicPlayerSongName():String
		return songs[curSelected].songName;

	public function musicPlayerHoldTime():Float
		return holdTime;

	public function advanceMusicPlayerHold(elapsed:Float):Void
		holdTime += elapsed;

	public function resetMusicPlayerHold():Void
		holdTime = 0;

	public function musicPlayerResetPressed():Bool
		return (touchPad != null && touchPad.buttonC.justPressed) || controls.RESET;

	public function musicPlayerVocals():FlxSound
		return vocals;

	public function musicPlayerOpponentVocals():FlxSound
		return opponentVocals;

	public function setMusicPlayerTip(text:String):Void
		bottomText.text = text;

	public function restoreMusicPlayerTip():Void
		bottomText.text = bottomString;

	override function update(elapsed:Float)
	{
		#if (MODS_ALLOWED && sys && !mobile)
		if (modImportOverlay != null)
		{
			super.update(elapsed);
			updateModImport();
			return;
		}
		#end
		if (freeplayTouchInputBlockTime > 0)
			freeplayTouchInputBlockTime -= elapsed;

		if (songs.length < 1)
			return;

		if (FlxG.sound.music != null && FlxG.sound.music.volume < 0.7)
			FlxG.sound.music.volume += 0.5 * elapsed;

		lerpScore = Math.floor(FlxMath.lerp(intendedScore, lerpScore, Math.exp(-elapsed * 24)));
		lerpRating = FlxMath.lerp(intendedRating, lerpRating, Math.exp(-elapsed * 12));

		if (Math.abs(lerpScore - intendedScore) <= 10)
			lerpScore = intendedScore;

		var touchSongAccept:Bool = false;
		if (!player.playingMusic)
			touchHandler.update(true, true, getTouchSongAt, function(index:Int, x:Float, y:Float)
			{
				if (index == curSelected)
					touchSongAccept = true;
				else
					changeSelection(index - curSelected);
			}, function(direction:Int) changeSelection(direction));

		if (Math.abs(lerpRating - intendedRating) <= 0.01)
			lerpRating = intendedRating;

		var shiftMult:Int = 1;
		if ((FlxG.keys.pressed.SHIFT || touchPad.buttonZ.justPressed) && !player.playingMusic)
			shiftMult = 3;

		if (!player.playingMusic)
		{
			#if (MODS_ALLOWED && sys && !mobile)
			if (FlxG.keys.justPressed.F5 && !FlxG.keys.anyJustPressed(ClientPrefs.keyBinds.get('screenshot')))
			{
				reloadModsFromFreeplay();
				return;
			}
			#end

			scoreText.text = Language.getPhrase('freeplay.score.personal_best', 'PERSONAL BEST: {1} ({2})',
				[lerpScore, AccuracyTools.format(lerpRating)]);
			positionHighscore();

			if (songs.length > 1)
			{
				if (FlxG.keys.justPressed.HOME)
				{
					curSelected = 0;
					changeSelection();
					holdTime = 0;
				}
				else if (FlxG.keys.justPressed.END)
				{
					curSelected = songs.length - 1;
					changeSelection();
					holdTime = 0;
				}
				if (controls.UI_UP_P || touchPad.buttonUp.justPressed)
				{
					changeSelection(-shiftMult);
					holdTime = 0;
				}
				if (controls.UI_DOWN_P || touchPad.buttonDown.justPressed)
				{
					changeSelection(shiftMult);
					holdTime = 0;
				}

				if (controls.UI_DOWN || controls.UI_UP || touchPad.buttonUp.pressed || touchPad.buttonDown.pressed)
				{
					var checkLastHold:Int = Math.floor((holdTime - 0.5) * 10);
					holdTime += elapsed;
					var checkNewHold:Int = Math.floor((holdTime - 0.5) * 10);

					if (holdTime > 0.5 && checkNewHold - checkLastHold > 0)
						changeSelection((checkNewHold - checkLastHold) * ((controls.UI_UP || touchPad.buttonUp.pressed) ? -shiftMult : shiftMult));
				}

				if (FlxG.mouse.wheel != 0)
				{
					FlxG.sound.play(Paths.sound('scrollMenu'), 0.2);
					changeSelection(-shiftMult * FlxG.mouse.wheel, false);
				}
			}

			if (controls.UI_LEFT_P || touchPad.buttonLeft.justPressed)
			{
				changeDiff(-1);
				_updateSongLastDifficulty();
			}
			else if (controls.UI_RIGHT_P || touchPad.buttonRight.justPressed)
			{
				changeDiff(1);
				_updateSongLastDifficulty();
			}
		}

		if (controls.BACK || touchPad.buttonB.justPressed #if android || FlxG.android.justReleased.BACK #end)
		{
			if (player.playingMusic)
			{
				FlxG.sound.music.stop();
				destroyFreeplayVocals();
				FlxG.sound.music.volume = 0;
				instPlaying = -1;

				player.playingMusic = false;
				player.switchPlayMusic();

				FlxG.sound.playMusic(Paths.music('freakyMenu'), 0);
				FlxTween.tween(FlxG.sound.music, {volume: 1}, 1);
			}
			else
			{
				persistentUpdate = false;
				FlxG.sound.play(Paths.sound('cancelMenu'));
				MusicBeatState.switchState(backend.ScriptableState.tryCreate('PlaySelectionState', new PlaySelectionState()));
				FlxTween.tween(FlxG.camera, {zoom: 0.6, alpha: -0.6}, 0.7, {ease: FlxEase.quartInOut});
				FlxTween.tween(bg, {alpha: 0}, 0.7, {ease: FlxEase.quartInOut});
				FlxTween.tween(checker, {alpha: 0}, 0.3, {ease: FlxEase.quartInOut});
				FlxTween.tween(gradientBar, {alpha: 0}, 0.3, {ease: FlxEase.quartInOut});
				FlxTween.tween(side, {alpha: 0}, 0.3, {ease: FlxEase.quartInOut});
				FlxTween.tween(sprDifficulty, {alpha: 0}, 0.3, {ease: FlxEase.quartInOut});
				FlxTween.tween(diffText, {alpha: 0}, 0.3, {ease: FlxEase.quartInOut});
				FlxTween.tween(scoreText, {alpha: 0}, 0.3, {ease: FlxEase.quartInOut});
				FlxTween.tween(disc, {alpha: 0, 'scale.x': 0}, 0.3, {ease: FlxEase.quartInOut});
				FlxTween.tween(innerDiscTop, {alpha: 0, 'scale.x': 0}, 0.3, {ease: FlxEase.quartInOut});
				FlxTween.tween(innerDiscBottom, {alpha: 0, 'scale.x': 0}, 0.3, {ease: FlxEase.quartInOut});
				for (item in grpSongs.members)
				{
					FlxTween.tween(item, {alpha: 0}, 0.9, {ease: FlxEase.quartInOut});
				}
			}
		}

		if ((FlxG.keys.justPressed.CONTROL || touchPad.buttonC.justPressed) && !player.playingMusic)
		{
			persistentUpdate = false;
			openSubState(backend.ScriptableSubstate.tryCreate('options.GameplayChangersSubstate', new GameplayChangersSubstate()));
			removeTouchPad();
		}
		else if (FlxG.keys.justPressed.SPACE || touchPad.buttonX.justPressed)
		{
			if (instPlaying != curSelected && !player.playingMusic)
			{
				if (!startSongPreview())
				{
					updateTexts(elapsed);
					super.update(elapsed);
					return;
				}
			}
			else if (instPlaying == curSelected && player.playingMusic)
				player.pauseOrResume(!player.playing);
		}
		else if ((controls.ACCEPT || touchPad.buttonA.justPressed || touchSongAccept) && !player.playingMusic)
		{
			persistentUpdate = false;

			var songLowercase:String = Paths.formatToSongPath(songs[curSelected].songName);
			var poop:String = Highscore.formatSong(songLowercase, curDifficulty);

			if (!loadChartWithChecker(poop, songLowercase))
			{
				persistentUpdate = true;
				updateTexts(elapsed);
				super.update(elapsed);
				return;
			}
			PlayState.isStoryMode = false;
			PlayState.isEndless = false;
			PlayState.isMarathon = false;
			PlayState.isFreeplay = true;
			PlayState.isSurvival = false;
			PlayState.storyDifficulty = curDifficulty;
			trace('CURRENT WEEK: ' + WeekData.getWeekFileName());
			@:privateAccess
			if (PlayState._lastLoadedModDirectory != Mods.currentModDirectory)
			{
				trace('CHANGED MOD DIRECTORY, RELOADING STUFF');
				Paths.freeGraphicsFromMemory();
			}

			FlxG.sound.play(Paths.sound('confirmMenu'), 100);

			FlxTween.tween(bg, {alpha: 0}, 0.6, {ease: FlxEase.quartInOut});
			FlxTween.tween(checker, {alpha: 0}, 0.6, {ease: FlxEase.quartInOut});
			FlxTween.tween(gradientBar, {alpha: 0}, 0.6, {ease: FlxEase.quartInOut});
			FlxTween.tween(side, {alpha: 0}, 0.8, {ease: FlxEase.quartInOut});
			FlxTween.tween(disc, {alpha: 0, 'scale.x': 0}, 0.8, {ease: FlxEase.quartInOut});
			FlxTween.tween(innerDiscTop, {alpha: 0, 'scale.x': 0}, 0.8, {ease: FlxEase.quartInOut});
			FlxTween.tween(innerDiscBottom, {alpha: 0, 'scale.x': 0}, 0.8, {ease: FlxEase.quartInOut});
			FlxTween.tween(scoreText, {y: 750, alpha: 0}, 0.8, {ease: FlxEase.quartInOut});
			FlxTween.tween(navi, {alpha: 0}, 0.8, {ease: FlxEase.quartInOut});
			FlxTween.tween(sprDifficulty, {y: 750, alpha: 0}, 0.8, {ease: FlxEase.quartInOut});
			FlxTween.tween(diffText, {y: 750, alpha: 0}, 0.8, {ease: FlxEase.quartInOut});
			for (item in grpSongs.members)
			{
				FlxTween.tween(item, {alpha: 0}, 0.9, {ease: FlxEase.quartInOut});
			}

			LoadingState.returnState = states.FreeplayStateSelector.create();
			new FlxTimer().start(0.9, function(tmr:FlxTimer)
			{
				openSubState(new ChartType());
			});
			#if !SHOW_LOADING_SCREEN FlxG.sound.music.stop(); #end
			stopMusicPlay = true;

			destroyFreeplayVocals();
			#if (MODS_ALLOWED && DISCORD_ALLOWED)
			DiscordClient.loadModRPC();
			#end
		}
		else if ((controls.RESET || touchPad.buttonY.justPressed) && !player.playingMusic)
		{
			persistentUpdate = false;
			openSubState(new ResetScoreSubState(songs[curSelected].songName, curDifficulty, songs[curSelected].songCharacter));
			removeTouchPad();
			FlxG.sound.play(Paths.sound('scrollMenu'));
		}

		updateTexts(elapsed);
		super.update(elapsed);
		updateFreeplayVisuals(elapsed);
	}

	function startSongPreview():Bool
	{
		destroyFreeplayVocals();
		FlxG.sound.music.volume = 0;

		Mods.currentModDirectory = songs[curSelected].folder;
		var songName:String = Paths.formatToSongPath(songs[curSelected].songName);
		var chartName:String = Highscore.formatSong(songName, curDifficulty);
		if (!loadChartWithChecker(chartName, songName))
			return false;

		if (PlayState.SONG.needsVoices)
		{
			vocals = new FlxSound();
			try
			{
				var playerVocals:String = getVocalFromCharacter(PlayState.SONG.player1);
				var loadedVocals = Paths.voices(PlayState.SONG.song,
					(playerVocals != null && playerVocals.length > 0) ? playerVocals : 'Player');
				if (loadedVocals == null)
					loadedVocals = Paths.voices(PlayState.SONG.song);

				if (loadedVocals != null && loadedVocals.length > 0)
				{
					vocals.load(loadedVocals);
					FlxG.sound.list.add(vocals);
					vocals.persist = vocals.looped = true;
					vocals.volume = 0.8;
					vocals.play();
					vocals.pause();
				}
				else
					vocals = FlxDestroyUtil.destroy(vocals);
			}
			catch (e:Dynamic)
			{
				trace('Could not load player vocals for Freeplay preview: $e');
				vocals = FlxDestroyUtil.destroy(vocals);
			}

			opponentVocals = new FlxSound();
			try
			{
				var opponentVocal:String = getVocalFromCharacter(PlayState.SONG.player2);
				var loadedOpponentVocals = Paths.voices(PlayState.SONG.song,
					(opponentVocal != null && opponentVocal.length > 0) ? opponentVocal : 'Opponent');
				if (loadedOpponentVocals != null && loadedOpponentVocals.length > 0)
				{
					opponentVocals.load(loadedOpponentVocals);
					FlxG.sound.list.add(opponentVocals);
					opponentVocals.persist = opponentVocals.looped = true;
					opponentVocals.volume = 0.8;
					opponentVocals.play();
					opponentVocals.pause();
				}
				else
					opponentVocals = FlxDestroyUtil.destroy(opponentVocals);
			}
			catch (e:Dynamic)
			{
				trace('Could not load opponent vocals for Freeplay preview: $e');
				opponentVocals = FlxDestroyUtil.destroy(opponentVocals);
			}
		}

		FlxG.sound.playMusic(Paths.inst(PlayState.SONG.song), 0.8);
		FlxG.sound.music.pause();
		instPlaying = curSelected;
		player.playingMusic = true;
		player.curTime = 0;
		player.switchPlayMusic();
		player.pauseOrResume(true);
		return true;
	}

	function updateFreeplayVisuals(elapsed:Float):Void
	{
		var frameScale:Float = elapsed * 60;
		checker.x += 0.27 * frameScale;
		checker.y -= 0.63 * frameScale;

		innerDiscBottom.x = disc.x + disc.width / 2 - innerDiscBottom.width / 2;
		innerDiscBottom.y = disc.y + disc.height / 2 - innerDiscBottom.height / 2;
		innerDiscBottom.angle = disc.angle;
		innerDiscBottom.scale.set(disc.scale.x, disc.scale.y);

		innerDiscTop.x = disc.x + disc.width / 2 - innerDiscTop.width / 2;
		innerDiscTop.y = disc.y + disc.height / 2 - innerDiscTop.height / 2;
		innerDiscTop.angle = disc.angle;
		innerDiscTop.scale.set(disc.scale.x, disc.scale.y);

		discIcon.x = disc.x + disc.width / 2 - discIcon.width / 2;
		discIcon.y = disc.y + disc.height / 2 - discIcon.height / 2;
		disc.angle += 0.6 * frameScale;
		discIcon.angle = disc.angle;
		discIcon.scale.set(disc.scale.x, disc.scale.y);
	}

	function loadChartWithChecker(chartName:String, songFolder:String):Bool
	{
		var checkerStarted:Float = Timer.stamp();
		var report:SongCheckReport = SongChecker.inspectRequest(chartName, songFolder);
		if (!report.hasErrors)
		{
			try
			{
				var song = Song.loadFromJson(chartName, songFolder);
				SongChecker.inspectSong(report, song);
				PlayState.isStoryMode = false;
				PlayState.isEndless = false;
				PlayState.isMarathon = false;
				PlayState.isFreeplay = true;
				PlayState.isSurvival = false;
				PlayState.storyDifficulty = curDifficulty;
			}
			catch (e:Dynamic)
			{
				report.add(SongCheckSeverity.ERROR, 'chart-load-exception',
					Language.getPhrase('freeplay.errors.chart_load_exception', 'Unexpected error while loading the chart: {1}', [Std.string(e)]), report.chartPath);
			}
		}
		SongLoadMetrics.recordChecker((Timer.stamp() - checkerStarted) * 1000 - SongLoadMetrics.chartMs);

		if (report.hasErrors)
		{
			PlayState.SONG = null; // Never leak the previously selected chart into PlayState.
			missingText.text = report.displayText();
			missingText.screenCenter(Y);
			missingText.visible = true;
			missingTextBG.visible = true;
			FlxG.sound.play(Paths.sound('cancelMenu'));
			trace(report.displayText(100));
			return false;
		}

		if (report.issues.length > 0)
			trace(report.displayText(100));
		return true;
	}

	function getVocalFromCharacter(char:String)
	{
		try
		{
			var path:String = Paths.getPath('characters/$char.json', TEXT);
			#if MODS_ALLOWED
			var character:Dynamic = Json.parse(File.getContent(path));
			#else
			var character:Dynamic = Json.parse(Assets.getText(path));
			#end
			return character.vocals_file;
		}
		catch (e:Dynamic)
		{
		}
		return null;
	}

	public static function destroyFreeplayVocals()
	{
		if (vocals != null)
			vocals.stop();
		vocals = FlxDestroyUtil.destroy(vocals);

		if (opponentVocals != null)
			opponentVocals.stop();
		opponentVocals = FlxDestroyUtil.destroy(opponentVocals);
	}

	function changeDiff(change:Int = 0)
	{
		if (player.playingMusic)
			return;

		curDifficulty = FlxMath.wrap(curDifficulty + change, 0, Difficulty.list.length - 1);
		#if !switch
		intendedScore = Highscore.getScore(songs[curSelected].songName, curDifficulty);
		intendedRating = Highscore.getRating(songs[curSelected].songName, curDifficulty);
		#end

		lastDifficultyName = Difficulty.getString(curDifficulty, false);
		var displayDiff:String = Difficulty.getString(curDifficulty);
		if (Difficulty.list.length > 1)
			diffText.text = '< ' + displayDiff.toUpperCase() + ' >';
		else
			diffText.text = displayDiff.toUpperCase();
		playDifficultyAnimation(displayDiff);

		positionHighscore();
		missingText.visible = false;
		missingTextBG.visible = false;
	}

	function getTouchSongAt(x:Float, y:Float):Int
	{
		for (index => item in grpSongs.members)
			if (item != null && item.visible && x >= item.x && x <= item.x + item.width && y >= item.y && y <= item.y + item.height)
				return index;
		return TouchScrollHandler.NO_TARGET;
	}

	function changeSelection(change:Int = 0, playSound:Bool = true)
	{
		if (player.playingMusic)
			return;

		curSelected = FlxMath.wrap(curSelected + change, 0, songs.length - 1);
		_updateSongLastDifficulty();
		if (playSound)
			FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);

		var newColor:Int = songs[curSelected].color;
		if (newColor != intendedColor)
		{
			intendedColor = newColor;
			FlxTween.cancelTweensOf(bg);
			FlxTween.color(bg, 0.5, bg.color, intendedColor, {ease: FlxEase.backIn});
		}
		var newCheckerColor:Int = songs[curSelected].checkerColor;
		if (newCheckerColor != intendedCheckerColor)
		{
			intendedCheckerColor = newCheckerColor;
			FlxTween.cancelTweensOf(checker);
			FlxTween.color(checker, 0.5, checker.color, intendedCheckerColor, {ease: FlxEase.backIn});
		}
		var newBottomColor:Int = songs[curSelected].bottomColor;
		if (newBottomColor != intendedBottomColor)
		{
			intendedBottomColor = newBottomColor;
			FlxTween.cancelTweensOf(side);
			FlxTween.color(side, 0.5, side.color, intendedBottomColor, {ease: FlxEase.backIn});

			FlxTween.cancelTweensOf(innerDiscTop);
			FlxTween.color(innerDiscTop, 0, innerDiscTop.color, songs[curSelected].discTopColor, {ease: FlxEase.backIn});

			FlxTween.cancelTweensOf(innerDiscBottom);
			FlxTween.color(innerDiscBottom, 0, innerDiscBottom.color, songs[curSelected].discBottomColor, {ease: FlxEase.backIn});
		}
		Mods.currentModDirectory = songs[curSelected].folder;
		discIcon.changeIcon(songs[curSelected].songCharacter);

		for (num => item in grpSongs.members)
		{
			var icon:HealthIcon = iconArray[num];
			item.alpha = num == curSelected ? 1 : 0.6;
			icon.alpha = 0;
		}

		PlayState.storyWeek = songs[curSelected].week;
		Difficulty.loadForSong(songs[curSelected].songName);

		var savedDiff:String = songs[curSelected].lastDifficulty;
		var lastDiff:Int = Difficulty.list.indexOf(lastDifficultyName);
		if (savedDiff != null && Difficulty.list.contains(savedDiff))
			curDifficulty = Math.round(Math.max(0, Difficulty.list.indexOf(savedDiff)));
		else if (lastDiff > -1)
			curDifficulty = lastDiff;
		else if (Difficulty.list.contains(Difficulty.getDefault()))
			curDifficulty = Math.round(Math.max(0, Difficulty.defaultList.indexOf(Difficulty.getDefault())));
		else
			curDifficulty = 0;

		changeDiff();
		_updateSongLastDifficulty();
	}

	inline private function _updateSongLastDifficulty()
		songs[curSelected].lastDifficulty = Difficulty.getString(curDifficulty, false);

	private function positionHighscore()
	{
		sprDifficulty.y = FlxG.height - sprDifficulty.height - 8;
		scoreText.y = sprDifficulty.y - 38;
		diffText.y = scoreText.y + 36;
		scoreText.x = FlxG.width / 2 - scoreText.width / 2;
		scoreBG.scale.x = FlxG.width - scoreText.x + 6;
		scoreBG.x = FlxG.width - (scoreBG.scale.x / 2);
		diffText.x = Std.int(scoreBG.x + (scoreBG.width / 2));
		diffText.x -= diffText.width / 2;
		sprDifficulty.x = FlxG.width / 2 - sprDifficulty.width / 2;
	}

	function playDifficultyAnimation(difficulty:String):Void
	{
		var animationName:String = difficulty.toLowerCase();
		switch (animationName)
		{
			case 'noob', 'easy', 'normal', 'hard', 'expert', 'insane', 'crazy', 'flip', 'fucked', 'hell', 'remix':
				sprDifficulty.animation.play(animationName);
				sprDifficulty.visible = true;
				diffText.alpha = 0;
			default:
				sprDifficulty.visible = false;
				diffText.alpha = 1;
				diffText.alignment = CENTER;
				diffText.setBorderStyle(OUTLINE, 0xFF000000, 5, 1);
				diffText.screenCenter(X);
				diffText.y = 250;
		}
	}

	var _drawDistance:Int = 4;
	var _lastVisibles:Array<Int> = [];

	public function updateTexts(elapsed:Float = 0.0)
	{
		lerpSelected = FlxMath.lerp(lerpSelected, curSelected, FlxMath.bound(elapsed * 9.6, 0, 1));
		_lastVisibles = [];

		for (i in 0...grpSongs.members.length)
		{
			var item:Alphabet = grpSongs.members[i];
			var icon:HealthIcon = iconArray[i];
			var offset:Float = i - lerpSelected;
			var scaledY:Float = offset * 1.3;
			var visible:Bool = Math.abs(offset) <= _drawDistance;
			item.visible = item.active = visible;
			icon.visible = icon.active = false;
			item.targetY = i - curSelected;
			item.alpha = i == curSelected ? 1 : 0.6;

			if (visible)
			{
				var targetX:Float = FlxG.width + 30;
				if (scaledY >= 0 && scaledY < 10)
					targetX = Math.exp(scaledY * 0.8) * 70 + FlxG.width * 0.1;
				else if (scaledY < 0 && scaledY > -20)
					targetX = Math.exp(scaledY * -0.8) * 70 + FlxG.width * 0.1;

				var targetY:Float = scaledY * 65 + FlxG.height * 0.39;
				var lerpAmount:Float = FlxMath.bound(elapsed * 9.6, 0, 1);
				item.x = FlxMath.lerp(item.x, Math.min(targetX, FlxG.width + 30), lerpAmount);
				item.y = FlxMath.lerp(item.y, targetY, lerpAmount);
				_lastVisibles.push(i);
			}
		}
	}

	#if (MODS_ALLOWED && sys && !mobile)
	function reloadModsFromFreeplay():Void
	{
		FlxG.sound.play(Paths.sound('scrollMenu'));
		WeekData.reloadWeekFiles(false);
		Mods.loadTopMod();
		persistentUpdate = false;
		MusicBeatState.switchState(FreeplayStateSelector.create());
	}

	function updateModImport():Void
	{
		if (!modImportOverlay.finished)
			return;
		if (modImportOverlay.succeeded)
		{
			modImportOverlay = null;
			reloadModsFromFreeplay();
			return;
		}
		if (controls.ACCEPT || controls.BACK)
		{
			remove(modImportOverlay, true);
			modImportOverlay.destroy();
			modImportOverlay = null;
		}
	}

	function importDroppedModFolder(path:String):Void
	{
		if (modImportOverlay != null || path == null || path.length < 1 || !FileSystem.exists(path) || !FileSystem.isDirectory(path))
			return;

		while (path.length > 1 && (path.endsWith('/') || path.endsWith('\\')))
			path = path.substr(0, path.length - 1);
		var folderName:String = Path.withoutDirectory(path);
		if (folderName == null || folderName.length < 1)
			return;

		modImportOverlay = new ModImportOverlay(path, Paths.mods(folderName), folderName);
		add(modImportOverlay);
	}

	function onDropFile(path:String):Void
	{
		if (modImportOverlay != null || (player != null && player.playingMusic))
			return;
		importDroppedModFolder(path);
	}
	#end

	override function destroy():Void
	{
		#if (MODS_ALLOWED && sys && !mobile)
		if (FlxG.stage != null && FlxG.stage.window != null)
			FlxG.stage.window.onDropFile.remove(onDropFile);
		#end

		super.destroy();

		FlxG.autoPause = ClientPrefs.data.autoPause;
		if (!stopMusicPlay && (FlxG.sound.music == null || !FlxG.sound.music.playing))
			FlxG.sound.playMusic(Paths.music('freakyMenu'));
	}
}

class SongMetadataPsych
{
	public var songName:String = "";
	public var week:Int = 0;
	public var songCharacter:String = "";
	public var color:Int = -7179779;
	public var checkerColor:Int = FlxColor.BLACK;
	public var bottomColor:Int = FlxColor.BLACK;
	public var discTopColor:Int = FlxColor.BLACK;
	public var discBottomColor:Int = FlxColor.BLACK;
	public var folder:String = "";
	public var lastDifficulty:String = null;

	public function new(song:String, week:Int, songCharacter:String, color:Int, checkerColor:Int, bottomColor:Int, discTopColor:Int, discBottomColor:Int)
	{
		this.songName = song;
		this.week = week;
		this.songCharacter = songCharacter;
		this.color = color;
		this.checkerColor = checkerColor;
		this.bottomColor = bottomColor;
		this.discTopColor = discTopColor;
		this.discBottomColor = discBottomColor;
		this.folder = Mods.currentModDirectory;
		if (this.folder == null)
			this.folder = '';
	}
}