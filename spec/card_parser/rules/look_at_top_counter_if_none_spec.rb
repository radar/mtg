# frozen_string_literal: true

require "spec_helper"

RSpec.describe "If you didn't put a card into your hand this way, put a +1/+1 counter on ~." do
  include_context "two player game"

  let(:text) do
    "Parsed Rosy Knight {1}{G}\nCreature — Elf Knight\nWhen ~ enters, look at the top six cards of your library. You may reveal an artifact or enchantment card from among them and put it into your hand. Put the rest on the bottom of your library in a random order. If you didn't put a card into your hand this way, put a +1/+1 counter on ~.\n2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedRosyKnight)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
    @artifact = Card("Panharmonicon", owner: p1)
    p1.library.add(@artifact)
  end

  let!(:knight) { ResolvePermanent("Parsed Rosy Knight", owner: p1) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "gets a counter when no card is taken" do
    game.skip_choice!
    game.settle!
    expect(knight.power).to eq(3)
  end

  it "gets no counter when a card is taken" do
    game.resolve_choice!(target: @artifact)
    expect(p1.hand.cards).to include(@artifact)
    expect(knight.power).to eq(2)
  end
end
