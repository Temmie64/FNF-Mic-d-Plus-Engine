package objects;

import import flixel.sound.FlxSound;

interface MusicPlayerPsychHost
{
	function musicPlayerControls():Controls;
	function musicPlayerSongName():String;
	function musicPlayerHoldTime():Float;
	function advanceMusicPlayerHold(elapsed:Float):Void;
	function resetMusicPlayerHold():Void;
	function musicPlayerResetPressed():Bool;
	function musicPlayerVocals():FlxSound;
	function musicPlayerOpponentVocals():FlxSound;
	function setMusicPlayerTip(text:String):Void;
	function restoreMusicPlayerTip():Void;
}
