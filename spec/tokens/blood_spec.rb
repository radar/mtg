# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::Tokens::Blood do
  include_context "two player game"

  let!(:blood) do
    ResolvePermanent("Grizzly Bears", owner: p1).create_token(token: described_class)
    game.settle!
    p1.permanents.by_name("Blood").first
  end

  it "is an artifact Blood token" do
    expect(blood).to be_token
    expect(blood.type?("Artifact")).to eq(true)
    expect(blood.type?("Blood")).to eq(true)
  end

  it "{1}, {T}, discard a card, sacrifice it: draw a card" do
    discarded = Card("Island", owner: p1)
    p1.hand.add(discarded)
    p1.add_mana(red: 1)

    p1.activate_ability(ability: blood.activated_abilities.first) do
      _1.pay_mana(generic: { red: 1 }).pay_discard(discarded)
    end
    game.stack.resolve!

    expect(discarded.zone).to be_graveyard
    expect(p1.hand.cards).not_to include(discarded)
    expect(p1.hand.count).to eq(8)
    expect(p1.permanents.by_name("Blood")).to be_empty
  end
end
