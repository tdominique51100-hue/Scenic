#pragma once

#include "CoreMinimal.h"
#include "Components/ActorComponent.h"
#include "ScenicSpikeComponent.generated.h"

class UChaosWheeledVehicleMovementComponent;

/**
 * ESSAI JETABLE : vérifie qu'on peut changer le frein d'une roue et simuler sa perte
 * pendant la conduite. À ajouter sur la voiture du modèle de projet Véhicule.
 * Touches : J remise en état, K frein avant gauche coupé, L plaquettes avant au métal,
 * P perte de la roue avant gauche. Voir docs/essai-unreal.md.
 */
UCLASS(ClassGroup = (Scenic), meta = (BlueprintSpawnableComponent))
class SCENICGARAGE_API UScenicSpikeComponent : public UActorComponent
{
	GENERATED_BODY()

public:
	UScenicSpikeComponent();

	virtual void TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction) override;

protected:
	virtual void BeginPlay() override;

private:
	struct FWheelDefaults { float Brake = 0.f; float Radius = 0.f; float Friction = 1.f; };

	bool ReadDefaults();
	void LoadRules();
	void SetFrontBrakes(float Left, float Right);
	void SetWheelLost(bool bLost);
	void MeasureStop(float DeltaTime);
	void Show(int32 Key, const FString& Text, const FColor& Color) const;

	UPROPERTY()
	TObjectPtr<UChaosWheeledVehicleMovementComponent> Vehicle;

	TArray<FWheelDefaults> Defaults;
	FString RulesText;
	FString StateText = TEXT("Normal");
	FString StopText = TEXT("Rouler a plus de 50 km/h puis freiner a fond");
	float WornShare = 0.45f;
	float RadiusShare = 1.f;
	bool bWheelLost = false;
	bool bAbove50 = false;
	bool bMeasuring = false;
	float StopMeters = 0.f;
};
