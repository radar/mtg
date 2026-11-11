# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Whenever you cast a spell of the chosen type, draw a card.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Banner Stone {3}\nArtifact\nAs ~ enters, choose a creature type.\nWhenever you cast a spell of the chosen type, draw a card.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedBannerStone)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
    ResolvePermanent("Parsed Banner Stone", owner: p1)
    game.resolve_choice!(creature_type: "Pegasus")
    game.tick!
  end

  def cast(name, player: p1)
    card = Card(name, owner: player)
    player.hand.add(card)
    player.add_mana(white: 3, green: 2)
    player.cast(card:) { |a| a.pay_mana(*payment_for(name)) }
    game.settle!
  end

  def payment_for(name)
    name == "Vryn Wingmare" ? [{ generic: { white: 2 }, white: 1 }] : [{ generic: { green: 1 }, green: 1 }]
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "draws when you cast a spell of the chosen type" do
    expect { cast("Vryn Wingmare"); game.stack.resolve!; game.settle! }.to change { p1.library.count }.by(-1)
  end

  it "does not draw for a spell of another type" do
    expect { cast("Grizzly Bears"); game.stack.resolve!; game.settle! }.not_to change { p1.library.count }
  end

  it "does not draw when the opponent casts a spell of the chosen type" do
    go_to_main_phase_for!(p2)
    expect { cast("Vryn Wingmare", player: p2); game.stack.resolve!; game.settle! }.not_to change { p1.library.count }
  end
end
