texture gTexture;
float gTime = 0.0;
float gWaveSpeed = 5.5;
float gWaveFreq = 16.0;
float gPulseMin = 0.76;

sampler2D TexSampler = sampler_state
{
    Texture = <gTexture>;
    AddressU = Clamp;
    AddressV = Clamp;
    MinFilter = Linear;
    MagFilter = Linear;
};

float4 RaceGatePS(float2 texCoord : TEXCOORD0, float4 diffuse : COLOR0) : COLOR0
{
    float4 texColor = tex2D(TexSampler, texCoord);

    float wave = 0.5 + 0.5 * sin((1.0 - texCoord.y) * gWaveFreq - gTime * gWaveSpeed);
    float boost = lerp(gPulseMin, 1.15, wave);

    float4 finalColor = texColor * diffuse;

    finalColor.a *= lerp(0.96, 1.0, wave);
    return finalColor;
}

technique RaceGateTechnique
{
    pass P0
    {
        AlphaBlendEnable = TRUE;
        SrcBlend = SRCALPHA;
        DestBlend = INVSRCALPHA;
        CullMode = NONE;
        ZWriteEnable = FALSE;
        PixelShader = compile ps_2_0 RaceGatePS();
    }
}
