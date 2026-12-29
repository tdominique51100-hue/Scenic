using UnrealBuildTool;

public class ScenicCore : ModuleRules
{
	public ScenicCore(ReadOnlyTargetRules Target) : base(Target)
	{
		// Règles en C++ standard, aussi compilées et testées hors d'Unreal (Tests/run.sh).
		PCHUsage = PCHUsageMode.NoPCHs;
		bUseUnity = false;
		PublicDependencyModuleNames.Add("Core");
	}
}
