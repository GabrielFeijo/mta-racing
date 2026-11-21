texture gTexture;
float gTime = 0.0;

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
    return tex2D(TexSampler, texCoord) * diffuse;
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
