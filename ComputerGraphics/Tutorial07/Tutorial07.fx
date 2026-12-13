// Based on the Microsoft Direct3D 11 tutorial sample.
// Copyright (c) Microsoft Corporation. All rights reserved.

Texture2D txDiffuse : register(t0);
SamplerState samLinear : register(s0);

cbuffer cbNeverChanges : register(b0)
{
    matrix View;
};

cbuffer cbChangeOnResize : register(b1)
{
    matrix Projection;
};

cbuffer cbChangesEveryFrame : register(b2)
{
    matrix World;
    float4 vMeshColor;
    float4 vLightPosition;
    float4 vLightColor;
    float4 vAttenuation;
};

struct VS_INPUT
{
    float4 Pos : POSITION;
    float2 Tex : TEXCOORD0;
    float3 Norm : NORMAL;
};

struct PS_INPUT
{
    float4 Pos : SV_POSITION;
    float2 Tex : TEXCOORD0;
    float3 Norm : TEXCOORD1;
    float3 PosW : TEXCOORD2;
};

PS_INPUT VS(VS_INPUT input)
{
    PS_INPUT output;
    float4 worldPos = mul(input.Pos, World);
    output.PosW = worldPos.xyz;
    output.Pos = mul(mul(worldPos, View), Projection);
    output.Norm = mul(float4(input.Norm, 0.0f), World).xyz;
    output.Tex = input.Tex;
    return output;
}

float4 PS(PS_INPUT input) : SV_Target
{
    float3 N = normalize(input.Norm);
    float3 toLight = vLightPosition.xyz - input.PosW;
    float d = max(length(toLight), 0.0001f);
    float3 L = toLight / d;
    float diffuse = saturate(dot(N, L));
    float attenuation = 1.0f / max(vAttenuation.x + vAttenuation.y * d + vAttenuation.z * d * d, 0.0001f);
    float4 texel = txDiffuse.Sample(samLinear, input.Tex) * vMeshColor;
    float3 color = texel.rgb * (0.10f + vLightColor.rgb * diffuse * attenuation);
    return float4(saturate(color), texel.a);
}
