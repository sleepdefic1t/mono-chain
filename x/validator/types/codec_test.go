package types_test

import (
	"testing"

	"github.com/stretchr/testify/require"

	codectypes "github.com/cosmos/cosmos-sdk/codec/types"
	sdk "github.com/cosmos/cosmos-sdk/types"

	"github.com/monolythium/mono-chain/x/validator/types"
)

func TestRegisterInterfaces_MsgRegisterValidatorResolvable(t *testing.T) {
	registry := codectypes.NewInterfaceRegistry()
	types.RegisterInterfaces(registry)

	resolved, err := registry.Resolve(sdk.MsgTypeURL(&types.MsgRegisterValidator{}))
	require.NoError(t, err)
	require.NotNil(t, resolved)
}

func TestRegisterInterfaces_MsgUpdateParamsResolvable(t *testing.T) {
	registry := codectypes.NewInterfaceRegistry()
	types.RegisterInterfaces(registry)

	resolved, err := registry.Resolve(sdk.MsgTypeURL(&types.MsgUpdateParams{}))
	require.NoError(t, err)
	require.NotNil(t, resolved)
}
