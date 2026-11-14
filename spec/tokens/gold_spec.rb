# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::Tokens::Gold do
  include_context "two player game"

  let!(:gold) do
    ResolvePermanent("Grizzly Bears", owner: p1).create_token(token: described_class, enters_tapped: true)
    game.settle!
    p1.permanents.by_name("Gold").first
  end

  it "is an artifact Gold token" do
    expect(gold).to be_token
    expect(gold.type?("Artifact")).to eq(true)
    expect(gold.type?("Gold")).to eq(true)
  end

  it "sacrifices itself for one mana of any color, even while tapped" do
    p1.activate_ability(ability: gold.activated_abilities.first) { _1.choose(:black) }

    expect(p1.mana_pool).to include(black: 1)
    expect(p1.permanents.by_name("Gold")).to be_empty
  end
end
