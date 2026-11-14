# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::Tokens::Junk do
  include_context "two player game"

  let!(:junk) do
    ResolvePermanent("Grizzly Bears", owner: p1).create_token(token: described_class)
    game.settle!
    p1.permanents.by_name("Junk").first
  end
  let(:top) { Card("Grizzly Bears", owner: p1) }

  def activate = p1.activate_ability(ability: junk.activated_abilities.first)

  def cast_top
    p1.add_mana(green: 2)
    p1.cast(card: top) { _1.pay_mana(generic: { green: 1 }, green: 1) }
  end

  it "is an artifact Junk token" do
    expect(junk).to be_token
    expect(junk.type?("Artifact")).to eq(true)
    expect(junk.type?("Junk")).to eq(true)
  end

  context "in the main phase" do
    before do
      go_to_main_phase!
      p1.library.add(top)
      activate
      game.stack.resolve!
    end

    it "exiles the top card of the library, which can be played this turn" do
      expect(game.exile.cards).to include(top)
      expect(p1.permanents.by_name("Junk")).to be_empty

      cast_top
      game.stack.resolve!
      expect(p1.creatures.by_name("Grizzly Bears").size).to eq(2)
    end

    it "can't play the card on a later turn" do
      2.times { game.next_turn }
      go_to_main_phase!

      expect { cast_top }.to raise_error(Magic::IllegalAction)
    end
  end

  it "can only be activated as a sorcery" do
    expect { activate }.to raise_error(Magic::IllegalAction)
  end
end
