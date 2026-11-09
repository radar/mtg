# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Effects::CreatePredefinedToken, "Eldrazi Spawn" do
  def parse(text) = Magic::CardParser::Effect.parse(text)
  let(:suffix) { 'creature token with "Sacrifice this token: Add {C}."' }

  it "creates one spawn" do
    expect(parse("Create a 0/1 colorless Eldrazi Spawn #{suffix}").resolve_call).to eq("create_token(token: Tokens::EldraziSpawn)")
  end

  it "creates several spawn" do
    text = 'Create three 0/1 colorless Eldrazi Spawn creature tokens with "Sacrifice this token: Add {C}."'
    expect(parse(text).resolve_call).to eq("create_token(token: Tokens::EldraziSpawn, amount: 3)")
  end
end
