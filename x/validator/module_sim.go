//go:build sims

package validator

import (
	"github.com/cosmos/cosmos-sdk/testutil/simsx"
	sdk "github.com/cosmos/cosmos-sdk/types"
	"github.com/cosmos/cosmos-sdk/types/module"
	simtypes "github.com/cosmos/cosmos-sdk/types/simulation"

	evmaddress "github.com/cosmos/evm/encoding/address"

	"github.com/monolythium/mono-chain/x/validator/simulation"
	"github.com/monolythium/mono-chain/x/validator/types"
)

var _ module.AppModuleSimulation = AppModule{}

/// Simulation (AppModuleSimulation gate)

// GenerateGenesisState creates a randomized GenState of the validator module.
func (AppModule) GenerateGenesisState(simState *module.SimulationState) {
	simulation.RandomizedGenState(simState)
}

// RegisterStoreDecoder registers a decoder for the validator module's types.
func (am AppModule) RegisterStoreDecoder(sdr simtypes.StoreDecoderRegistry) {
	sdr[types.StoreKey] = simtypes.NewStoreDecoderFuncFromCollectionsSchema(am.keeper.Schema)
}

// WeightedOperations satisfies the AppModuleSimulation interface (gate stub).
// Actual operations are registered via WeightedOperationsX.
func (AppModule) WeightedOperations(module.SimulationState) []simtypes.WeightedOperation {
	return nil
}

/// Simulation (simsx behavior)

// WeightedOperationsX registers weighted validator module operations for simulation.
func (am AppModule) WeightedOperationsX(weights simsx.WeightSource, reg simsx.Registry) {
	valAddrCodec := evmaddress.NewEvmCodec(
		sdk.GetConfig().GetBech32ValidatorAddrPrefix(),
	)
	reg.Add(
		weights.Get("msg_register_validator", 100),
		simulation.MsgRegisterValidatorFactory(
			am.keeper,
			am.stakingKeeper,
			valAddrCodec,
		),
	)
}

// ProposalMsgsX registers governance proposal messages for simulation.
func (AppModule) ProposalMsgsX(weights simsx.WeightSource, reg simsx.Registry) {
	reg.Add(weights.Get("msg_update_validator_params", 100), simulation.MsgUpdateParamsFactory())
}
