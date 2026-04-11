//go:build sims

package burn

import (
	"github.com/cosmos/cosmos-sdk/testutil/simsx"
	"github.com/cosmos/cosmos-sdk/types/module"
	simtypes "github.com/cosmos/cosmos-sdk/types/simulation"

	"github.com/monolythium/mono-chain/x/burn/simulation"
	"github.com/monolythium/mono-chain/x/burn/types"
)

var _ module.AppModuleSimulation = AppModule{}

/// Simulation (AppModuleSimulation gate)

// GenerateGenesisState creates a randomized GenState of the burn module.
func (AppModule) GenerateGenesisState(simState *module.SimulationState) {
	simulation.RandomizedGenState(simState)
}

// RegisterStoreDecoder registers a decoder for the burn module's types.
func (am AppModule) RegisterStoreDecoder(sdr simtypes.StoreDecoderRegistry) {
	sdr[types.StoreKey] = simtypes.NewStoreDecoderFuncFromCollectionsSchema(am.keeper.Schema)
}

// WeightedOperations satisfies the AppModuleSimulation interface (gate stub).
// Actual operations are registered via WeightedOperationsX.
func (AppModule) WeightedOperations(module.SimulationState) []simtypes.WeightedOperation {
	return nil
}

/// Simulation (simsx behavior)

// WeightedOperationsX registers weighted burn module operations for simulation.
func (AppModule) WeightedOperationsX(weights simsx.WeightSource, reg simsx.Registry) {
	reg.Add(weights.Get("msg_burn", 100), simulation.MsgBurnFactory())
}

// ProposalMsgsX registers governance proposal messages for simulation.
func (AppModule) ProposalMsgsX(weights simsx.WeightSource, reg simsx.Registry) {
	reg.Add(weights.Get("msg_update_burn_params", 100), simulation.MsgUpdateParamsFactory())
}
