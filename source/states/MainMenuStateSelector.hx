package states;

import backend.ClientPrefs;
import backend.ScriptableState;
import flixel.FlxState;
import states.plus.MainMenuStatePlus;
import states.micup.MainMenuStateMicUp;

class MainMenuStateSelector
{
	public static function create():FlxState
	{
		#if (HSCRIPT_ALLOWED && MODS_ALLOWED)
		if (backend.Mods.launchedMod != null && backend.Mods.launchedMod.length > 0)
		{
			var modMenu = scripting.ScriptedStates.loadStateFromMod('MainMenuState', [], backend.Mods.launchedMod);
			if (modMenu != null) return modMenu;
		}
		#end
		if (ClientPrefs.data.mainMenuStyle == 'MicUp')
			return ScriptableState.tryCreate('MainMenuStateMicUp', new MainMenuStateMicUp());
		return ClientPrefs.data.mainMenuStyle == 'Plus'
			? ScriptableState.tryCreate('MainMenuStatePlus', new MainMenuStatePlus())
			: ScriptableState.tryCreate('MainMenuState', new MainMenuState());
	}
}
