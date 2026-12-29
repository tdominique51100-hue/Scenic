using UnrealBuildTool;

public class ScenicGarage : ModuleRules
{
	public ScenicGarage(ReadOnlyTargetRules Target) : base(Target)
	{
		PCHUsage = PCHUsageMode.UseExplicitOrSharedPCHs;
		PublicDependencyModuleNames.AddRange(new[] { "Core", "CoreUObject", "Engine" });
		PrivateDependencyModuleNames.AddRange(new[]
		{
			"ScenicCore", "ChaosVehicles", "ChaosVehiclesCore", "PhysicsCore", "InputCore", "Projects"
		});
	}
}
