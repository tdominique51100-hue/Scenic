#include "ScenicSpikeComponent.h"

#include "ChaosVehicleWheel.h"
#include "ChaosWheeledVehicleMovementComponent.h"
#include "Components/SkeletalMeshComponent.h"
#include "Engine/Engine.h"
#include "GameFramework/Pawn.h"
#include "GameFramework/PlayerController.h"
#include "InputCoreTypes.h"
#include "Interfaces/IPluginManager.h"
#include "Misc/FileHelper.h"
#include "Misc/Paths.h"

#include "ScenicBrake.h"

namespace
{
	// Ordre des roues du modèle de projet Véhicule.
	constexpr int32 FrontLeft = 0;
	constexpr int32 FrontRight = 1;

	std::string ReadData(const TCHAR* Name)
	{
		TArray<uint8> Bytes;
		const TSharedPtr<IPlugin> Plugin = IPluginManager::Get().FindPlugin(TEXT("ScenicGarage"));
		if (!Plugin || !FFileHelper::LoadFileToArray(Bytes, *FPaths::Combine(Plugin->GetBaseDir(), TEXT("Data"), Name)))
		{
			return std::string();
		}
		return std::string(reinterpret_cast<const char*>(Bytes.GetData()), Bytes.Num());
	}
}

UScenicSpikeComponent::UScenicSpikeComponent()
{
	PrimaryComponentTick.bCanEverTick = true;
}

void UScenicSpikeComponent::BeginPlay()
{
	Super::BeginPlay();
	Vehicle = GetOwner()->FindComponentByClass<UChaosWheeledVehicleMovementComponent>();
	LoadRules();
}

void UScenicSpikeComponent::LoadRules()
{
	Scenic::Data Data;
	std::string Error;
	if (!Scenic::LoadData(ReadData(TEXT("parts.csv")), ReadData(TEXT("bolts.csv")), ReadData(TEXT("values.csv")), Data, Error))
	{
		RulesText = FString(TEXT("Regles non chargees : ")) + UTF8_TO_TCHAR(Error.c_str());
		return;
	}
	Scenic::Assembly Car(Data);
	const Scenic::BrakeState Cold;
	const double Fresh = Scenic::BrakeTorqueNm(Car, Scenic::Side::AVG, Cold, 1.0);
	Car.Part(Scenic::Side::AVG, "plaquette_int").wear = 1.0;
	const double Worn = Scenic::BrakeTorqueNm(Car, Scenic::Side::AVG, Cold, 1.0);
	WornShare = static_cast<float>(Worn / Fresh);
	RulesText = FString::Printf(TEXT("Regles chargees : %d pieces, frein neuf %.0f Nm, au metal %.0f Nm"),
		static_cast<int32>(Data.parts.size()), Fresh, Worn);
}

bool UScenicSpikeComponent::ReadDefaults()
{
	if (Defaults.Num() > 0)
	{
		return true;
	}
	if (!Vehicle || Vehicle->Wheels.Num() < 4)
	{
		return false;
	}
	for (const UChaosVehicleWheel* Wheel : Vehicle->Wheels)
	{
		FWheelDefaults D;
		D.Brake = Wheel->MaxBrakeTorque;
		D.Radius = Wheel->WheelRadius;
		D.Friction = Wheel->FrictionForceMultiplier;
		Defaults.Add(D);
	}
	return true;
}

void UScenicSpikeComponent::SetFrontBrakes(float Left, float Right)
{
	Vehicle->SetWheelMaxBrakeTorque(FrontLeft, Defaults[FrontLeft].Brake * Left);
	Vehicle->SetWheelMaxBrakeTorque(FrontRight, Defaults[FrontRight].Brake * Right);
}

void UScenicSpikeComponent::SetWheelLost(bool bLost)
{
	bWheelLost = bLost;
	Vehicle->SetWheelFrictionMultiplier(FrontLeft, Defaults[FrontLeft].Friction * (bLost ? 0.3f : 1.f));
	USkeletalMeshComponent* Mesh = GetOwner()->FindComponentByClass<USkeletalMeshComponent>();
	if (Mesh && Vehicle->WheelSetups.IsValidIndex(FrontLeft))
	{
		const FName Bone = Vehicle->WheelSetups[FrontLeft].BoneName;
		if (bLost)
		{
			Mesh->HideBoneByName(Bone, PBO_None);
		}
		else
		{
			Mesh->UnHideBoneByName(Bone);
		}
	}
}

void UScenicSpikeComponent::MeasureStop(float DeltaTime)
{
	const float Speed = FMath::Abs(Vehicle->GetForwardSpeed()) / 100.f; // m/s
	const float Limit = 50.f / 3.6f;
	if (Speed > Limit)
	{
		bAbove50 = true;
		bMeasuring = false;
	}
	else if (bAbove50)
	{
		bAbove50 = false;
		bMeasuring = true;
		StopMeters = 0.f;
	}
	if (bMeasuring)
	{
		StopMeters += Speed * DeltaTime;
		if (Speed < 0.3f)
		{
			bMeasuring = false;
			StopText = FString::Printf(TEXT("Arret depuis 50 km/h : %.1f m (%s)"), StopMeters, *StateText);
		}
	}
	Show(3, FString::Printf(TEXT("%.0f km/h - %s"), Speed * 3.6f, *StopText), FColor::Yellow);
}

void UScenicSpikeComponent::Show(int32 Key, const FString& Text, const FColor& Color) const
{
	if (GEngine)
	{
		GEngine->AddOnScreenDebugMessage(84000 + Key, 1.f, Color, Text);
	}
}

void UScenicSpikeComponent::TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction)
{
	Super::TickComponent(DeltaTime, TickType, ThisTickFunction);
	if (!ReadDefaults())
	{
		Show(1, TEXT("Essai Scenic : voiture Chaos a 4 roues introuvable"), FColor::Red);
		return;
	}
	const APawn* Pawn = Cast<APawn>(GetOwner());
	const APlayerController* Player = Pawn ? Cast<APlayerController>(Pawn->GetController()) : nullptr;
	if (Player)
	{
		if (Player->WasInputKeyJustPressed(EKeys::J))
		{
			SetFrontBrakes(1.f, 1.f);
			SetWheelLost(false);
			StateText = TEXT("Normal");
		}
		else if (Player->WasInputKeyJustPressed(EKeys::K))
		{
			SetWheelLost(false);
			SetFrontBrakes(0.f, 1.f);
			StateText = TEXT("Frein avant gauche coupe");
		}
		else if (Player->WasInputKeyJustPressed(EKeys::L))
		{
			SetWheelLost(false);
			SetFrontBrakes(WornShare, WornShare);
			StateText = TEXT("Plaquettes avant au metal");
		}
		else if (Player->WasInputKeyJustPressed(EKeys::P))
		{
			SetFrontBrakes(0.f, 1.f);
			SetWheelLost(true);
			StateText = TEXT("Roue avant gauche perdue");
		}
	}

	// Le rayon change en douceur pour ne pas faire sauter la voiture.
	const float Wanted = bWheelLost ? 0.3f : 1.f;
	if (RadiusShare != Wanted)
	{
		RadiusShare = FMath::FInterpConstantTo(RadiusShare, Wanted, DeltaTime, 2.f);
		Vehicle->SetWheelRadius(FrontLeft, Defaults[FrontLeft].Radius * RadiusShare);
	}

	Show(1, RulesText, RulesText.StartsWith(TEXT("Regles chargees")) ? FColor::Green : FColor::Red);
	Show(2, StateText + TEXT("   [J] normal  [K] frein AVG coupe  [L] plaquettes usees  [P] perte roue"), FColor::Cyan);
	MeasureStop(DeltaTime);
}
