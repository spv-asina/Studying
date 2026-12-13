// Based on the Microsoft Direct3D 11 tutorial sample.
// Copyright (c) Microsoft Corporation. All rights reserved.

cbuffer ConstantBuffer : register(b0)
{
    matrix World;
    matrix View;
    matrix Projection;
    float4 vLightDir;
    float4 vLightColor;
    float4 vCameraPos;
    float4 vOutputColor;
};

struct VS_INPUT
{
    float4 Pos : POSITION;
    float3 Norm : NORMAL;
};

struct PS_INPUT
{
    float4 Pos : SV_POSITION;
    float3 Norm : TEXCOORD0;
    float3 PosW : TEXCOORD1;
};

PS_INPUT VS(VS_INPUT input)
{
    PS_INPUT output;
    float4 worldPos = mul(input.Pos, World);
    output.PosW = worldPos.xyz;
    output.Pos = mul(mul(worldPos, View), Projection);
    output.Norm = mul(float4(input.Norm, 0.0f), World).xyz;
    return output;
}

float4 PS(PS_INPUT input) : SV_Target
{
    float3 N = normalize(input.Norm);
    float3 L = normalize(vLightDir.xyz);
    float3 V = normalize(vCameraPos.xyz - input.PosW);
    float diffuse = saturate(dot(N, L));
    float3 R = reflect(-L, N);
    float specular = diffuse > 0.0f ? pow(saturate(dot(R, V)), 24.0f) : 0.0f;
    float3 material = float3(0.10f, 0.64f, 0.24f);
    float3 color = 0.10f * material + vLightColor.rgb *
        (0.85f * diffuse * material + 0.55f * specular);
    return float4(saturate(color), 1.0f);
}

float4 PSSolid(PS_INPUT input) : SV_Target
{
    return vOutputColor;
}
